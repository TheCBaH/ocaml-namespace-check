Fixtures: an installed library "pkg" (native + Melange trees) with conforming
units, private units, a stray unit and archives built from two modules.

  $ mkdir -p lib/pkg/.private lib/pkg/sub mel/pkg/.objs/melange lib/extra
  $ touch lib/pkg/pkg.cmi lib/pkg/pkg__Util.cmi lib/pkg/.private/pkg__Inner.cmi \
  >   lib/pkg/helper.cmi lib/pkg/sub/stray.cmi lib/pkg/pkg_unix.cmi lib/pkg/pkgx.cmi \
  >   lib/extra/extra.cmi mel/pkg/.objs/melange/pkg.cmj mel/pkg/.objs/melange/leak.cmj
  $ echo 'let x = 1' > pkg_a.ml && echo 'let y = 2' > loose.ml
  $ ocamlc -c pkg_a.ml loose.ml && ocamlc -a -o lib/pkg/pkg.cma pkg_a.cmo loose.cmo
  $ ocamlopt -c pkg_a.ml loose.ml && ocamlopt -a -o lib/pkg/pkg.cmxa pkg_a.cmx loose.cmx
  $ rm -f *.cm* *.o lib/pkg/pkg.a

Report without --fail: violations are listed, exit 0.

  $ namespace-check --prefix pkg native=lib mel=mel
  
  == mel  ($TESTCASE_ROOT/mel)
     files: 0 cmi, 2 cmj, 0 cma, 0 cmxa
    interfaces (.cmi/.cmj), __X stripped:
      VIOLATION Leak                         provider=pkg  x1 (cmj)
      ok        Pkg                          provider=pkg  x1 (cmj)
    summary: interface units 2 (violating 1, excepted 0, ok 1); compiled units 0 (violating 0, excepted 0, ok 0)
  
  == native  ($TESTCASE_ROOT/lib)
     files: 8 cmi, 0 cmj, 1 cma, 1 cmxa
    interfaces (.cmi/.cmj), __X stripped:
      VIOLATION Extra                        provider=extra  x1 (cmi)
      VIOLATION Helper                       provider=pkg  x1 (cmi)
      VIOLATION Pkgx                         provider=pkg  x1 (cmi)
      VIOLATION Stray                        provider=pkg/sub  x1 (cmi)
      ok        Pkg                          provider=pkg  x3 (cmi)
      ok        Pkg_unix                     provider=pkg  x1 (cmi)
    compiled units (ocamlobjinfo .cma/.cmxa), __X stripped:
      VIOLATION Loose                        provider=pkg  x2 (cma cmxa)
      ok        Pkg_a                        provider=pkg  x2 (cma cmxa)
    summary: interface units 6 (violating 4, excepted 0, ok 2); compiled units 2 (violating 1, excepted 0, ok 1)
  
  RESULT: 6 violation(s), 0 missing libraries

Exceptions, expected libraries, quiet mode and --fail.

  $ cat > exceptions <<'X'
  > # config provider unit
  > native  pkg*     helper   # excused
  > *       extra    extra
  > mel     pkg      Leak
  > native  nowhere  never
  > X
  $ printf 'native pkg\n* missing\n' > expect
  $ namespace-check --fail -q --prefix Pkg --exceptions exceptions --expect-libs expect native=lib mel=mel
  
  == mel  ($TESTCASE_ROOT/mel)
     files: 0 cmi, 2 cmj, 0 cma, 0 cmxa
    interfaces (.cmi/.cmj), __X stripped:
      EXCEPTED  Leak                         provider=pkg  x1 (cmj)
    MISSING library: missing
    summary: interface units 2 (violating 0, excepted 1, ok 1); compiled units 0 (violating 0, excepted 0, ok 0)
  
  == native  ($TESTCASE_ROOT/lib)
     files: 8 cmi, 0 cmj, 1 cma, 1 cmxa
    interfaces (.cmi/.cmj), __X stripped:
      VIOLATION Pkgx                         provider=pkg  x1 (cmi)
      VIOLATION Stray                        provider=pkg/sub  x1 (cmi)
      EXCEPTED  Extra                        provider=extra  x1 (cmi)
      EXCEPTED  Helper                       provider=pkg  x1 (cmi)
    compiled units (ocamlobjinfo .cma/.cmxa), __X stripped:
      VIOLATION Loose                        provider=pkg  x2 (cma cmxa)
    MISSING library: missing
    warning: unused exception: native nowhere never
    summary: interface units 6 (violating 2, excepted 2, ok 2); compiled units 2 (violating 1, excepted 0, ok 1)
  
  RESULT: 3 violation(s), 2 missing libraries
  [1]

Several prefixes (comma lists, '-' and '.' normalized) and one configuration
merged from two directories.

  $ namespace-check --fail -q --prefix pkg,pkg-x --prefix stray.x --prefix extra a=lib/pkg a=lib/extra
  
  == a  ($TESTCASE_ROOT/lib/pkg, $TESTCASE_ROOT/lib/extra)
     files: 8 cmi, 0 cmj, 1 cma, 1 cmxa
    interfaces (.cmi/.cmj), __X stripped:
      VIOLATION Helper                       provider=pkg  x1 (cmi)
      VIOLATION Pkgx                         provider=pkg  x1 (cmi)
      VIOLATION Stray                        provider=sub  x1 (cmi)
    compiled units (ocamlobjinfo .cma/.cmxa), __X stripped:
      VIOLATION Loose                        provider=pkg  x2 (cma cmxa)
    summary: interface units 6 (violating 3, excepted 0, ok 3); compiled units 2 (violating 1, excepted 0, ok 1)
  
  RESULT: 4 violation(s), 0 missing libraries
  [1]

Inventory problems exit 2.

  $ namespace-check --prefix pkg native=nowhere
  ERROR: inventory 'native': directory missing: nowhere
  FAILED: inventory problems above (exit 2)
  [2]
  $ mkdir empty && namespace-check --prefix pkg e=empty
  ERROR: inventory 'e': empty (no .cmi .cmj .cma .cmxa under $TESTCASE_ROOT/empty)
  FAILED: inventory problems above (exit 2)
  [2]
  $ ln -s gone lib/pkg/gone.cmi && namespace-check --prefix pkg native=lib
  ERROR: inventory 'native': broken symlinks:
  $TESTCASE_ROOT/lib/pkg/gone.cmi
  FAILED: inventory problems above (exit 2)
  [2]
  $ rm lib/pkg/gone.cmi
  $ printf 'a b\n' > bad && namespace-check --prefix pkg --exceptions bad native=lib
  bad exceptions line: a b
  [2]
  $ namespace-check --prefix pkg --ocamlobjinfo false native=lib
  ERROR: false failed on $TESTCASE_ROOT/lib/pkg/pkg.cma: 
  ERROR: false failed on $TESTCASE_ROOT/lib/pkg/pkg.cmxa: 
  FAILED: inventory problems above (exit 2)
  [2]

Usage errors exit 2.

  $ namespace-check native=lib
  --prefix is required
  [2]
  $ namespace-check --prefix pkg
  no inventories given
  [2]
  $ namespace-check --prefix pkg lib
  not NAME=DIR: lib
  [2]
  $ namespace-check --prefix pkg --exceptions nowhere native=lib
  cannot read nowhere
  [2]
  $ namespace-check --bogus native=lib 2>/dev/null
  [2]
