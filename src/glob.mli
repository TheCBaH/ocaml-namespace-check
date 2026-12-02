(** Shell-style globs: [*] matches any string (including [/]), [?] any one character. *)

val matches : string -> string -> bool
(** [matches pattern s] *)
