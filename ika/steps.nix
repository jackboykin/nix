# What Nix does not know yet, it asks for. A step is a value, a reason why there is none, or a line of shell (hands.sh) and
# what follows from its answer. `walk` goes on for as long as the answers are there, and says what is still wanted
with builtins; rec {
  inherit (builtins) all any attrNames attrValues concatMap elem elemAt filter foldl' fromJSON genList groupBy head isString length listToAttrs match pathExists readFile replaceStrings sort split stringLength substring tail;

  done = value: {inherit value;};
  no = why: {inherit why;};
  ask = command: next: {inherit command next;};
  # the first of these that leads to something
  first = steps: why: if steps == [] then no why else try (head steps) (first (tail steps) why);
  try = step: other:
    if step ? command then step // {next = a: try (step.next a) other; failed = other;}
    else if step ? why then other
    else step;

  walk = answers: step: let
    key = hashString "sha256" step.command;
    at = "${answers}/${key}";
  in
    if !(step ? command) then step
    else if pathExists at then walk answers (step.next (readFile at))
    else if pathExists "${at}.no" then walk answers (step.failed or (no (head (lines (readFile "${at}.no") ++ ["nobody answers"]))))
    else {wants = "${key} ${step.command}";};

  # ---- text
  q = s: "'${replaceStrings ["'"] ["'\\''"] s}'"; # what comes from outside is never shell
  literal = replaceStrings ["\\" "." "+" "*" "?" "(" ")" "[" "]" "{" "}" "|" "^" "$"] ["\\\\" "\\." "\\+" "\\*" "\\?" "\\(" "\\)" "\\[" "\\]" "\\{" "\\}" "\\|" "\\^" "\\$"];
  cut = at: s: filter isString (split (literal at) s);
  lines = s: filter (l: l != "") (cut "\n" s);
  join = concatStringsSep;
  has = prefix: s: substring 0 (stringLength prefix) s == prefix;
  after = n: s: substring n (-1) s;
  part = pattern: s: let m = match pattern s; in if m == null then null else head m;

  # ---- lists
  take = n: list: genList (elemAt list) (if n < length list then n else length list);
  drop = n: list: genList (i: elemAt list (i + n)) (if n < length list then length list - n else 0);
  find = test: list: head (filter test list ++ [null]);

  # ---- versions
  numbers = v: map (n: fromJSON (part "0*([0-9]+)" n)) (filter (n: isString n && n != "") (split "[^0-9]+" v));
  plain = replaceStrings ["_" "-"] ["." "."];
  newer = a: b: compareVersions (plain a) (plain b) > 0;
}
