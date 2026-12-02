(** Rule files: whitespace-separated fields, [#] starts a comment, blank lines ignored. *)

type exception_rule = {
  config : string;  (** glob over configuration names *)
  provider : string;  (** glob over providers *)
  unit_glob : string;  (** glob over lower-cased top-level unit names *)
}

type expect = {
  config : string;  (** glob over configuration names *)
  provider : string;  (** provider that must be present, compared exactly *)
}

val exceptions : string -> (exception_rule list, string list) result
(** Lines [CONFIG PROVIDER UNIT]. *)

val expect_libs : string -> (expect list, string list) result
(** Lines [CONFIG PROVIDER]. *)
