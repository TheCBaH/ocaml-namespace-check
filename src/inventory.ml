type record = { config : string; root : string; ext : string; path : string; unit_name : string }

let normalize path =
  let parts =
    List.fold_left
      (fun acc -> function
        | "" | "." -> acc | ".." -> ( match acc with [] -> [] | _ :: rest -> rest) | p -> p :: acc)
      [] (String.split_on_char '/' path)
  in
  String.concat "/" ("" :: List.rev parts)

let absolute dir = if Filename.is_relative dir then Filename.concat (Sys.getcwd ()) dir else dir
let unit_exts = [ "cmi"; "cmj"; "cma"; "cmxa" ]

let extension base =
  match String.rindex_opt base '.' with
  | Some i -> (String.sub base 0 i, String.sub base (i + 1) (String.length base - i - 1))
  | None -> (base, base)

(* Follows symlinks like [find -L]; directories are visited once by (dev, inode). *)
let walk root =
  let visited = Hashtbl.create 64 in
  let files = ref [] and broken = ref [] and errors = ref [] in
  let rec dir path =
    match Sys.readdir path with
    | exception Sys_error e -> errors := e :: !errors
    | names -> Array.iter (fun name -> entry (path ^ "/" ^ name) name) names
  and entry path name =
    match Unix.stat path with
    | { st_kind = S_DIR; st_dev; st_ino; _ } ->
        if not (Hashtbl.mem visited (st_dev, st_ino)) then (
          Hashtbl.add visited (st_dev, st_ino) ();
          dir path)
    | { st_kind = S_REG; _ } ->
        if List.mem (snd (extension name)) unit_exts then files := path :: !files
    | _ -> ()
    | exception Unix.Unix_error _ -> if Glob.matches "*.cm*" name then broken := path :: !broken
  in
  (match Unix.stat root with
  | { st_dev; st_ino; _ } -> Hashtbl.add visited (st_dev, st_ino) ()
  | exception Unix.Unix_error _ -> ());
  dir (if root = "" then "/" else root);
  (List.sort compare !files, List.sort compare !broken, List.rev !errors)

let rec chop_newlines s =
  let n = String.length s in
  if n > 0 && s.[n - 1] = '\n' then chop_newlines (String.sub s 0 (n - 1)) else s

let run_objinfo objinfo file =
  let words = List.filter (( <> ) "") (String.split_on_char ' ' objinfo) in
  let cmd = Bos.Cmd.(of_list words % file) in
  match Bos.OS.Cmd.(run_out ~err:err_run_out cmd |> out_string ~trim:false) with
  | Ok (text, (_, `Exited 0)) -> Ok (chop_newlines text)
  | Ok (text, _) -> Error (chop_newlines text)
  | Error (`Msg m) -> Error m

let unit_names text =
  let strip prefix line =
    let n = String.length prefix in
    if String.length line >= n && String.sub line 0 n = prefix then
      Some (String.sub line n (String.length line - n))
    else None
  in
  List.filter_map
    (fun line ->
      match strip "Unit name: " line with Some u -> Some u | None -> strip "Name: " line)
    (String.split_on_char '\n' text)

let scan ~objinfo (config, dir) =
  let errors = ref [] in
  let error fmt = Printf.ksprintf (fun s -> errors := s :: !errors) fmt in
  let records =
    if config = "" || dir = "" then (
      error "ERROR: bad inventory '%s=%s'" config dir;
      [])
    else if not (Sys.file_exists dir && Sys.is_directory dir) then (
      error "ERROR: inventory '%s': directory missing: %s" config dir;
      [])
    else
      let root = normalize (absolute dir) in
      let root = if root = "/" then "" else root in
      let files, broken, walk_errors = walk root in
      List.iter (fun e -> error "ERROR: inventory '%s': %s" config e) walk_errors;
      if broken <> [] then (
        error "ERROR: inventory '%s': broken symlinks:\n%s" config (String.concat "\n" broken);
        [])
      else if files = [] then (
        error "ERROR: inventory '%s': empty (no .cmi .cmj .cma .cmxa under %s)" config root;
        [])
      else
        List.concat_map
          (fun path ->
            let stem, ext = extension (Filename.basename path) in
            let record unit_name = { config; root; ext; path; unit_name } in
            match ext with
            | "cma" | "cmxa" -> (
                match run_objinfo objinfo path with
                | Ok text -> List.map record (unit_names text)
                | Error out ->
                    error "ERROR: %s failed on %s: %s" objinfo path out;
                    [])
            | _ -> [ record stem ])
          files
  in
  (records, List.rev !errors)
