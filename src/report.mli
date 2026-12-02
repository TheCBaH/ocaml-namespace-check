(** Classifying units against the package prefixes and rendering the report. *)

type summary = { violations : int; missing : int }

val render :
  quiet:bool ->
  prefixes:string list ->
  exceptions:Rules.exception_rule list ->
  expect:Rules.expect list ->
  Inventory.record list ->
  string * summary
(** A unit conforms when its top-level name (text before the first [__] after the first character)
    equals a prefix or starts with [prefix_], compared case-insensitively after mapping [-] and [.]
    in prefixes to [_]. Units are grouped by configuration and reported in byte order. [quiet] omits
    conforming units. *)
