let matches pattern s =
  let pl = String.length pattern and sl = String.length s in
  let rec go p i =
    if p = pl then i = sl
    else
      match pattern.[p] with
      | '*' -> go (p + 1) i || (i < sl && go p (i + 1))
      | '?' -> i < sl && go (p + 1) (i + 1)
      | c -> i < sl && s.[i] = c && go (p + 1) (i + 1)
  in
  go 0 0
