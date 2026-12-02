type exception_rule = { config : string; provider : string; unit_glob : string }
type expect = { config : string; provider : string }

let read_lines file =
  let ic = open_in_bin file in
  let rec loop acc =
    match input_line ic with line -> loop (line :: acc) | exception End_of_file -> List.rev acc
  in
  Fun.protect ~finally:(fun () -> close_in ic) (fun () -> loop [])

let fields line =
  let line = match String.index_opt line '#' with Some i -> String.sub line 0 i | None -> line in
  (line, Astring.String.fields ~empty:false line)

let parse ~what ~arity make file =
  let errors, rules =
    List.fold_left
      (fun (errors, rules) line ->
        match fields line with
        | _, [] -> (errors, rules)
        | _, words when List.length words = arity -> (errors, make words :: rules)
        | line, _ -> (Printf.sprintf "bad %s line: %s" what line :: errors, rules))
      ([], []) (read_lines file)
  in
  if errors = [] then Ok (List.rev rules) else Error (List.rev errors)

let exceptions file =
  parse ~what:"exceptions" ~arity:3
    (function
      | [ config; provider; u ] -> { config; provider; unit_glob = String.lowercase_ascii u }
      | _ -> assert false)
    file

let expect_libs file =
  parse ~what:"expect-libs" ~arity:2
    (function [ config; provider ] -> { config; provider } | _ -> assert false)
    file
