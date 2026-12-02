(** Collecting compilation units from a directory tree. *)

type record = {
  config : string;  (** configuration (inventory) name *)
  root : string;  (** absolute, logically normalized inventory directory *)
  ext : string;  (** [cmi], [cmj], [cma] or [cmxa] *)
  path : string;  (** file the unit was found in *)
  unit_name : string;  (** file stem for [.cmi]/[.cmj], [ocamlobjinfo] unit name otherwise *)
}

val scan : objinfo:string -> string * string -> record list * string list
(** [scan ~objinfo (config, dir)] searches [dir] recursively (following symlinks) for
    [.cmi .cmj .cma .cmxa], in byte order of their paths. [objinfo] is a command split on spaces.
    Returns the records and error messages; any error means the inventory is unusable. *)
