type status = Violation | Excepted | Ok

let status_rank = function Violation -> 1 | Excepted -> 2 | Ok -> 3

let is_drop = function
  | ".private" | ".public_cmi" | ".objs" | "byte" | "native" | "melange" -> true
  | _ -> false

let provider ~root path =
  let rel =
    String.sub path (String.length root + 1) (String.length path - String.length root - 1)
  in
  match List.rev (String.split_on_char '/' rel) with
  | [] -> ""
  | _file :: rev_dirs -> (
      match List.filter (fun d -> not (is_drop d)) (List.rev rev_dirs) with
      | [] -> (
          match
            List.find_opt
              (fun p -> p <> "" && not (is_drop p))
              (List.rev (String.split_on_char '/' root))
          with
          | Some p -> p
          | None -> "")
      | dirs -> String.concat "/" dirs)

let normalize_prefix p =
  String.lowercase_ascii (String.map (function '-' | '.' -> '_' | c -> c) p)

let top_level raw =
  let top = String.capitalize_ascii raw in
  let rec find i =
    if i + 1 >= String.length top then top
    else if top.[i] = '_' && top.[i + 1] = '_' then String.sub top 0 i
    else find (i + 1)
  in
  find 1

let conforming prefixes top =
  let lt = String.lowercase_ascii top in
  List.exists
    (fun p ->
      lt = p
      || (String.length lt > String.length p && String.sub lt 0 (String.length p + 1) = p ^ "_"))
    prefixes

type row = { mutable count : int; mutable exts : string list (* reversed *) }

type config = {
  name : string;
  mutable roots : string list; (* reversed *)
  paths : (string, unit) Hashtbl.t;
  files : (string, int) Hashtbl.t;
  providers : (string, unit) Hashtbl.t;
  rows : (int * status * string * string, row) Hashtbl.t;
}

type summary = { violations : int; missing : int }

let render ~quiet ~prefixes ~exceptions ~expect (records : Inventory.record list) =
  let prefixes = List.map normalize_prefix prefixes in
  let exceptions = Array.of_list exceptions in
  let used = Array.make (Array.length exceptions) false in
  let configs = Hashtbl.create 8 and order = ref [] in
  let config name =
    match Hashtbl.find_opt configs name with
    | Some c -> c
    | None ->
        let c =
          {
            name;
            roots = [];
            paths = Hashtbl.create 64;
            files = Hashtbl.create 4;
            providers = Hashtbl.create 16;
            rows = Hashtbl.create 64;
          }
        in
        Hashtbl.add configs name c;
        order := name :: !order;
        c
  in
  List.iter
    (fun (r : Inventory.record) ->
      let c = config r.config in
      if not (List.mem r.root c.roots) then c.roots <- r.root :: c.roots;
      if not (Hashtbl.mem c.paths r.path) then (
        Hashtbl.add c.paths r.path ();
        Hashtbl.replace c.files r.ext (1 + Option.value ~default:0 (Hashtbl.find_opt c.files r.ext)));
      let prov = provider ~root:r.root r.path in
      Hashtbl.replace c.providers prov ();
      let group = match r.ext with "cma" | "cmxa" -> 2 | _ -> 1 in
      let top = top_level r.unit_name in
      let status =
        if conforming prefixes top then Ok
        else
          let ltop = String.lowercase_ascii top in
          let rec find k =
            if k = Array.length exceptions then Violation
            else
              let (e : Rules.exception_rule) = exceptions.(k) in
              if
                Glob.matches e.config r.config && Glob.matches e.provider prov
                && Glob.matches e.unit_glob ltop
              then (
                used.(k) <- true;
                Excepted)
              else find (k + 1)
          in
          find 0
      in
      let key = (group, status, top, prov) in
      let row =
        match Hashtbl.find_opt c.rows key with
        | Some row -> row
        | None ->
            let row = { count = 0; exts = [] } in
            Hashtbl.add c.rows key row;
            row
      in
      row.count <- row.count + 1;
      if not (List.mem r.ext row.exts) then row.exts <- r.ext :: row.exts)
    records;
  let order = List.rev !order in
  let missing name =
    List.filter_map
      (fun (x : Rules.expect) ->
        let c = Hashtbl.find configs name in
        if Glob.matches x.config name && not (Hashtbl.mem c.providers x.provider) then
          Some x.provider
        else None)
      expect
    |> List.stable_sort compare
  in
  let unused = Hashtbl.create 8 in
  Array.iteri
    (fun k (e : Rules.exception_rule) ->
      if (not used.(k)) && e.config <> "*" then
        match List.find_opt (Glob.matches e.config) order with
        | Some name ->
            let text = String.concat " " [ e.config; e.provider; e.unit_glob ] in
            Hashtbl.replace unused name
              (text :: Option.value ~default:[] (Hashtbl.find_opt unused name))
        | None -> ())
    exceptions;
  let b = Buffer.create 4096 in
  let pf fmt = Printf.bprintf b fmt in
  let violations = ref 0 and missing_total = ref 0 in
  List.iter
    (fun name ->
      let c = Hashtbl.find configs name in
      let files ext = Option.value ~default:0 (Hashtbl.find_opt c.files ext) in
      pf "\n== %s  (%s)\n   files: %d cmi, %d cmj, %d cma, %d cmxa\n" name
        (String.concat ", " (List.rev c.roots))
        (files "cmi") (files "cmj") (files "cma") (files "cmxa");
      let rows =
        Hashtbl.fold (fun k row acc -> (k, row) :: acc) c.rows []
        |> List.sort (fun ((g1, s1, t1, p1), _) ((g2, s2, t2, p2), _) ->
            compare (g1, status_rank s1, t1, p1) (g2, status_rank s2, t2, p2))
      in
      let n = Array.make 3 0 and v = Array.make 3 0 and e = Array.make 3 0 and o = Array.make 3 0 in
      List.iter
        (fun ((g, status, top, prov), row) ->
          if n.(g) = 0 then
            pf "%s\n"
              (if g = 1 then "  interfaces (.cmi/.cmj), __X stripped:"
               else "  compiled units (ocamlobjinfo .cma/.cmxa), __X stripped:");
          n.(g) <- n.(g) + 1;
          let tag =
            match status with
            | Violation ->
                v.(g) <- v.(g) + 1;
                incr violations;
                "VIOLATION"
            | Excepted ->
                e.(g) <- e.(g) + 1;
                "EXCEPTED "
            | Ok ->
                o.(g) <- o.(g) + 1;
                "ok       "
          in
          if not (status = Ok && quiet) then
            pf "    %s %-28s provider=%s  x%d (%s)\n" tag top prov row.count
              (String.concat " " (List.rev row.exts)))
        rows;
      List.iter
        (fun p ->
          incr missing_total;
          pf "  MISSING library: %s\n" p)
        (missing name);
      List.iter
        (pf "  warning: unused exception: %s\n")
        (List.sort compare (Option.value ~default:[] (Hashtbl.find_opt unused name)));
      pf
        "  summary: interface units %d (violating %d, excepted %d, ok %d); compiled units %d \
         (violating %d, excepted %d, ok %d)\n"
        n.(1) v.(1) e.(1) o.(1) n.(2) v.(2) e.(2) o.(2))
    (List.sort compare order);
  pf "\nRESULT: %d violation(s), %d missing librar%s\n" !violations !missing_total
    (if !missing_total = 1 then "y" else "ies");
  (Buffer.contents b, { violations = !violations; missing = !missing_total })
