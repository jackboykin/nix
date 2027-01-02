# What Nix does not know yet, it asks for. A step is a value, a reason why there is none, or a question (a list of words, see
# hands.rs) and what follows from its answer. `walk` goes on for as long as the answers are there, and says what is still wanted
with builtins; rec {
  inherit (builtins) all any attrNames attrValues concatMap elem elemAt filter foldl' fromJSON genList groupBy head isList isString length listToAttrs match pathExists readFile replaceStrings sort split stringLength substring tail;

  done = value: {inherit value;};
  no = why: {inherit why;};
  ask = words: next: {inherit words next;};
  get = url: ask ["get" url];
  json = url: next: ask ["json" url] (said: next (fromJSON said));
  # the first of these that leads to something
  first = steps: why: if steps == [] then no why else try (head steps) (first (tail steps) why);
  try = step: other:
    if step ? words then step // {next = a: try (step.next a) other; failed = other;}
    else if step ? why then other
    else step;

  key = words: hashString "sha256" (toJSON words);
  walk = answers: step: let
    at = "${answers}/${key step.words}";
  in
    if !(step ? words) then step
    else if pathExists at then walk answers (step.next (readFile at))
    else if pathExists "${at}.no" then walk answers (step.failed or (no (head (lines (readFile "${at}.no") ++ ["nobody answers"]))))
    else {wants = step.words;};

  # ---- text
  literal = replaceStrings ["\\" "." "+" "*" "?" "(" ")" "[" "{" "|" "^" "$"] ["\\\\" "\\." "\\+" "\\*" "\\?" "\\(" "\\)" "\\[" "\\{" "\\|" "\\^" "\\$"];
  cut = at: s: filter isString (split (literal at) s);
  lines = s: filter (l: l != "") (cut "\n" s);
  join = concatStringsSep;
  has = prefix: s: substring 0 (stringLength prefix) s == prefix;
  after = n: s: substring n (-1) s;
  part = pattern: s: let m = match pattern s; in if m == null then null else head m;

  # every part of a text that is like this, as its groups
  each = pattern: s: filter isList (split pattern s);
  # a part of it: what follows this, up to that
  between = from: to: s: let rest = tail (cut from s); in if rest == [] then null else head (cut to (head rest));

  # ---- lists
  take = n: list: genList (elemAt list) (if n < length list then n else length list);
  drop = n: list: genList (i: elemAt list (i + n)) (if n < length list then length list - n else 0);
  last = list: elemAt list (length list - 1);
  find = test: list: head (filter test list ++ [null]);

  # ---- versions
  numbers = v: map (n: fromJSON (part "0*([0-9]+)" n)) (filter (n: isString n && n != "") (split "[^0-9]+" v));
  plain = replaceStrings ["_" "-"] ["." "."];
  newer = a: b: compareVersions (plain a) (plain b) > 0;
  highest = list: head (sort newer list ++ [null]);
}
