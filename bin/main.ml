open Namespace_check

let split_inventory spec =
  match String.index_opt spec '=' with
  | Some i -> Some (String.sub spec 0 i, String.sub spec (i + 1) (String.length spec - i - 1))
  | None -> None

let run fail quiet prefixes exceptions expect objinfo inventories =
  let prefixes = List.concat_map (String.split_on_char ',') prefixes |> List.filter (( <> ) "") in
  let usage msg =
    prerr_endline msg;
    2
  in
  let readable = function
    | None -> true
    | Some f -> (
        match open_in_bin f with
        | ic ->
            close_in ic;
            true
        | exception Sys_error _ ->
            Printf.eprintf "cannot read %s\n" f;
            false)
  in
  match List.find_opt (fun s -> split_inventory s = None) inventories with
  | Some s -> usage ("not NAME=DIR: " ^ s)
  | None -> (
      if inventories = [] then usage "no inventories given"
      else if prefixes = [] then usage "--prefix is required"
      else if not (readable exceptions && readable expect) then 2
      else
        let load parse = function None -> Ok [] | Some f -> parse f in
        match (load Rules.exceptions exceptions, load Rules.expect_libs expect) with
        | Ok exceptions, Ok expect ->
            let records, errors =
              List.fold_left
                (fun (records, errors) spec ->
                  let r, e = Inventory.scan ~objinfo (Option.get (split_inventory spec)) in
                  (records @ r, errors @ e))
                ([], []) inventories
            in
            if errors <> [] then (
              List.iter prerr_endline errors;
              prerr_endline "FAILED: inventory problems above (exit 2)";
              2)
            else
              let text, summary = Report.render ~quiet ~prefixes ~exceptions ~expect records in
              print_string text;
              if fail && summary.violations + summary.missing > 0 then 1 else 0
        | r1, r2 ->
            let errors = function Ok _ -> [] | Error e -> e in
            List.iter prerr_endline (errors r1 @ errors r2);
            2)

open Cmdliner

let cmd =
  let fail =
    Arg.(value & flag & info [ "fail" ] ~doc:"Exit 1 on any violation or missing library.")
  in
  let quiet = Arg.(value & flag & info [ "q"; "quiet" ] ~doc:"Do not list conforming units.") in
  let prefixes =
    Arg.(
      value & opt_all string []
      & info [ "prefix" ] ~docv:"P"
          ~doc:
            "Allowed prefix, e.g. $(b,Rivet) or $(b,Rivet_native_exec); $(b,-) and $(b,.) count as \
             $(b,_). Repeatable; comma lists accepted. Required.")
  in
  let exceptions =
    Arg.(
      value
      & opt (some string) None
      & info [ "exceptions" ] ~docv:"FILE"
          ~doc:"Lines $(i,CONFIG PROVIDER UNIT) (globs, $(b,#) comments) that excuse a violation.")
  in
  let expect =
    Arg.(
      value
      & opt (some string) None
      & info [ "expect-libs" ] ~docv:"FILE"
          ~doc:"Lines $(i,CONFIG PROVIDER): providers that must be present.")
  in
  let objinfo =
    Arg.(
      value & opt string "ocamlobjinfo"
      & info [ "ocamlobjinfo" ] ~docv:"CMD" ~doc:"Command (split on spaces) listing archive units.")
  in
  let inventories =
    Arg.(
      value & pos_all string []
      & info [] ~docv:"NAME=DIR"
          ~doc:
            "An inventory: configuration name and a directory searched recursively (symlinks \
             followed) for .cmi .cmj .cma .cmxa. Repeat $(i,NAME) to merge directories into one \
             configuration.")
  in
  let exits =
    Cmd.Exit.
      [
        info 0 ~doc:"report printed (findings ignored without $(b,--fail))";
        info 1 ~doc:"findings under $(b,--fail)";
        info 2 ~doc:"usage error, unreadable rules, missing or empty inventory";
      ]
  in
  Cmd.v
    (Cmd.info "namespace-check" ~exits
       ~doc:"check that every compilation unit a package installs carries its prefix")
    Term.(const run $ fail $ quiet $ prefixes $ exceptions $ expect $ objinfo $ inventories)

let () =
  exit
    (match Cmd.eval_value cmd with
    | Ok (`Ok code) -> code
    | Ok (`Help | `Version) -> 0
    | Error _ -> 2)
