#!/usr/bin/env bash
# Checks one one-pager page.
#   check.sh [--words N] [--sections N] [--no-evals] <page.html> [<output folder>]
# It checks the page's script with node, checks the page rules that text can
# show, and renders the page in headless Chromium at 360, 700 and 1280 px in
# light and dark. It prints one line per check and exits 1 when one fails.
#   --words N     the word budget (default 1450). Text in pre and code, and in
#                 elements that start hidden, is not counted.
#   --sections N  the most sections the page may hold (default 8).
#   --no-evals    the page's form has no Evals section.
# Set CHROMIUM to the browser binary when the script does not find one.
# Set CLICK to CSS selectors separated by commas, and the script clicks each
# one after load and renders the page again as clicked-1280, so a state other
# than the first is checked too:
#   CLICK='[data-step="2"],[data-op=swap]' check.sh page.html out
# Set NAMES to names the page must not hold, separated by commas, and the
# script fails when the page or the sources.tsv beside it holds one as a
# whole word.
# Set CONTENTS=1 for a collection's contents page, which has no Evals section.
set -u
budget=1450
max_sections=8
evals=1
while [ $# -gt 0 ]; do
  case $1 in
    --words) budget=${2:?--words needs a number}; shift 2 ;;
    --sections) max_sections=${2:?--sections needs a number}; shift 2 ;;
    --no-evals) evals=0; shift ;;
    --) shift; break ;;
    -*) echo "unknown option $1" >&2; exit 2 ;;
    *) break ;;
  esac
done
[ -n "${CONTENTS:-}" ] && evals=0
page=${1:?usage: check.sh [--words N] [--sections N] [--no-evals] <page.html> [<output folder>]}
out=${2:-$(mktemp -d)}
mkdir -p "$out"
# Chromium opens each render by a file:// address, which needs an absolute path.
out=$(cd "$out" && pwd)
failed=0
fail() { echo "FAIL  $*"; failed=1; }
pass() { echo "ok    $*"; }
warn() { echo "WARN  $*"; }

# 1. The script parses.
if command -v node >/dev/null; then
  awk '/<script>/{on=1;next} /<\/script>/{on=0} on' "$page" > "$out/page.js"
  if node --check "$out/page.js" 2> "$out/node.err"; then pass "node --check"; else fail "node --check: $(head -3 "$out/node.err")"; fi
else
  warn "node is not installed, so the script was not checked"
fi

# 2. Page rules that the text shows.
has() { grep -Eq -- "$1" "$page"; }
has 'light-dark\(' && pass "light-dark() colours" || fail "no light-dark() colours"
has '\[data-theme=dark\]' && pass "data-theme override" || fail "no :root[data-theme=dark] rule"
has '<script[^>]+src=' && fail "a script loads from a URL" || pass "no external script"
has '<img[^>]+src="https?:' && fail "an image loads from a URL" || pass "no external image"
has 'svg text\{fill:' && pass "SVG text has an explicit fill" || fail "no 'svg text{fill:...}' rule"
has 'prefers-reduced-motion' && pass "reduced-motion rule" || fail "no prefers-reduced-motion rule"
last=$(grep -n '</script>' "$page" | tail -1 | cut -d: -f1)
body=$(grep -n '</body>' "$page" | tail -1 | cut -d: -f1)
if [ -n "$last" ] && [ -n "$body" ] && [ $((body - last)) -le 2 ]; then pass "script is last in body"; else [ -z "$last" ] && pass "no script" || fail "the script is not the last element of body"; fi
if [ -n "$last" ]; then
  awk '/<script>/{getline; print; exit}' "$page" | grep -q '^{' && pass "script wrapped in { }" || fail "the script does not start with a { block"
fi
sections=$(grep -c '<section' "$page")
[ "$sections" -le "$max_sections" ] && pass "$sections sections" || fail "$sections sections; the budget is $max_sections"
if [ "$evals" -eq 0 ]; then pass "no Evals section is expected"; else has 'id="evals"' && pass "Evals section" || fail "no section with id=evals"; fi

# 3. Register. Each match is a line to rewrite or to defend.
# The visible text, without styles, scripts, pre blocks, inline code and
# elements that start hidden (the hidden attribute or a class named hidden).
text() {
  perl -0ne '
    s/<style\b.*?<\/style>//gs; s/<script\b.*?<\/script>//gs; s/<!--.*?-->//gs;
    s/<pre\b.*?<\/pre>/ /gs; s/<code\b.*?<\/code>/ /gs;
    my $skip = 0; my $out = "";
    for my $tok (split /(<[^>]*>)/) {
      if ($tok =~ /^<\s*(\/?)\s*([a-zA-Z][\w-]*)([^>]*)>$/) {
        my ($close, $tag, $rest) = ($1, lc $2, $3);
        my $void = $rest =~ /\/\s*$/ || $tag =~ /^(br|hr|img|input|meta|link|wbr|col|source)$/;
        if ($skip) { $skip += $close ? -1 : ($void ? 0 : 1); }
        elsif (!$close && !$void && ($rest =~ /\shidden(\s|=|$)/ || $rest =~ /class="[^"]*(^|[\s"])hidden(\s|")/ || $rest =~ /class="([^"]*\s)?hidden(\s[^"]*)?"/)) { $skip = 1; }
        $out .= " ";
      } elsif (!$skip) { $out .= $tok; }
    }
    print $out;' "$page"
}
banned='not just|not only|isn.t just|more than just|rather than|instead of|game.chang|seamless|powerful|unlock|leverag|robust|magic|simply|supercharg|revolution|cutting.edge|state.of.the.art|deep dive|at its core|the key insight|imagine |(^|[^a-z])let.s |in short|in other words|(^|[^a-z])enter |spoiler|turns out'
if text | grep -Ein -- "$banned" > "$out/register.txt"; then warn "register: $(wc -l < "$out/register.txt" | tr -d ' ') lines to read again, in $out/register.txt"; else pass "no banned phrase"; fi
text | grep -En '[A-Za-z][^.?!]*\?( |$)' | awk 'NF > 6' > "$out/questions.txt"
if [ -s "$out/questions.txt" ]; then warn "question marks in running text: $(wc -l < "$out/questions.txt" | tr -d ' ') lines in $out/questions.txt"; else pass "no rhetorical question"; fi
words=$(text | wc -w | tr -d ' ')
[ "$words" -le "$budget" ] && pass "$words words of visible text, without pre and code" || warn "$words words of visible text; the budget is $budget by this count"
long=$(sed -e '/<style>/,/<\/style>/d' -e '/<script>/,/<\/script>/d' "$page" | grep -E '<(p|li|dd)[ >]' | sed 's/<[^>]*>//g' | awk '{ if (NF > 45) n++ } END { print n+0 }')
[ "$long" -eq 0 ] && pass "no block over 45 words" || warn "$long paragraphs or bullets run over 45 words"

# 3a. Lists, leads and headings to read again.
shape=$(perl -0ne '
  s/<style\b.*?<\/style>//gs; s/<script\b.*?<\/script>//gs; s/<!--.*?-->//gs;
  while (/<ul>(.*?)<\/ul>/gs) { my $l = $1; next if $l =~ /class="row/; my $n = () = $l =~ /<li\b/g; print "a list has $n bullets\n" if $n > 4; }
  while (/<p class="lead">(.*?)<\/p>/gs) { my $s = $1; $s =~ s/<[^>]*>//g; my $n = () = $s =~ /[.!?](?=\s+[A-Z]|\s*$)/g; print "a lead has $n sentences: " . substr($s, 0, 50) . "\n" if $n > 2; }
  while (/<h[12][^>]*>(.*?)<\/h[12]>/gs) { my $s = $1; $s =~ s/<[^>]*>//g; print "heading to check against the title rule: $s\n" if $s =~ /^\s*(Why|How|What|Where)\b/; }
' "$page")
if [ -n "$shape" ]; then printf '%s\n' "$shape" | while IFS= read -r line; do warn "$line"; done; else pass "lists, leads and headings"; fi

# 3b. Names from another context. NAMES='alpha,beta' fails the page when it or
# the sources.tsv beside it holds one of the names, in any letter case.
if [ -n "${NAMES:-}" ]; then
  # Each name is matched as fixed text, so a name such as c++ is not read as a
  # regular expression.
  args=()
  IFS=, read -ra list <<< "$NAMES"
  for name in "${list[@]}"; do
    name=$(printf '%s' "$name" | sed -e 's/^ *//' -e 's/ *$//')
    [ -n "$name" ] && args+=(-e "$name")
  done
  hits=""
  errors=""
  for f in "$page" "$(dirname "$page")/sources.tsv"; do
    [ -f "$f" ] || continue
    [ ${#args[@]} -gt 0 ] || break
    n=$(grep -Fiwc "${args[@]}" -- "$f" 2> "$out/names.err")
    # grep exits 2 when it cannot search, and the check then fails.
    if [ $? -gt 1 ]; then errors="$errors $(basename "$f"): $(head -1 "$out/names.err");"; continue; fi
    [ "$n" -gt 0 ] && hits="$hits $(basename "$f"): $n lines;"
  done
  if [ -n "$errors" ]; then fail "the NAMES check could not run:$errors"
  elif [ -n "$hits" ]; then fail "names from another context:$hits list them with grep -Fiwn -e <name> <file>"
  else pass "none of the names in NAMES"; fi
fi

# 4. Render.
chrome=${CHROMIUM:-}
if [ -z "$chrome" ]; then
  for c in "$HOME"/Library/Caches/ms-playwright/chromium_headless_shell-*/*/chrome-headless-shell \
           "$HOME"/.cache/ms-playwright/chromium_headless_shell-*/*/chrome-headless-shell \
           "/Applications/Chromium.app/Contents/MacOS/Chromium" \
           "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
           "$(command -v chromium 2>/dev/null)" "$(command -v chromium-browser 2>/dev/null)" "$(command -v google-chrome 2>/dev/null)"; do
    if [ -n "$c" ] && [ -x "$c" ]; then chrome=$c; break; fi
  done
fi
if [ -z "$chrome" ]; then
  warn "no Chromium found, so the page was not rendered; open it at 360, 700 and 1280 px in both themes by hand"
else
  probe='<script>addEventListener("load",()=>{const w=innerWidth;const bad=[];document.querySelectorAll("body *").forEach(e=>{const r=e.getBoundingClientRect();if(r.width&&r.right>w+1){let p=e,clip=false;while(p=p.parentElement){const o=getComputedStyle(p).overflowX;if(o==="auto"||o==="scroll"||o==="hidden"){clip=p!==document.body;if(clip)break}}if(!clip)bad.push(e.tagName.toLowerCase()+(e.id?"#"+e.id:"")+(e.className&&e.className.baseVal===undefined?"."+String(e.className).split(" ")[0]:""))}});const small=[];document.querySelectorAll("button,input,select,a[href]").forEach(e=>{const r=e.getBoundingClientRect();if(e.tagName==="A"&&getComputedStyle(e).display==="inline")return;if(r.width&&r.height<43.5)small.push(e.tagName.toLowerCase()+":"+Math.round(r.height))});document.documentElement.setAttribute("data-check",JSON.stringify({w:w,sw:document.documentElement.scrollWidth,h:document.documentElement.scrollHeight,bad:bad.slice(0,6),small:small.slice(0,6)}))})</script>'
  # A long page is unreadable as one image, so the script renders it again in
  # tiles of 1,400 px. Each tile is the page shifted up by a negative margin.
  tiles() { # <html file> <name> <width> <height>
    local y=0 n=0 h
    while [ "$y" -lt "$4" ]; do
      h=$(($4 - y)); [ "$h" -gt 1400 ] && h=1400
      { cat "$1"; printf '<style>html{margin-top:-%spx!important}</style>\n' "$y"; } > "$2-tile.html"
      "$chrome" --headless --disable-gpu --hide-scrollbars --window-size="$3","$h" --virtual-time-budget=4000 --screenshot="$2-tile$n.png" "file://$2-tile.html" >/dev/null 2>&1
      y=$((y + 1400)); n=$((n + 1))
    done
    rm -f "$2-tile.html"
  }
  for theme in light dark; do
    for width in 360 700 1280; do
      copy="$out/$theme-$width.html"
      sed -e "s/<html lang=\"en\"[^>]*>/<html lang=\"en\" data-theme=\"$theme\">/" "$page" > "$copy"
      printf '%s\n' "$probe" >> "$copy"
      dom=$("$chrome" --headless --disable-gpu --hide-scrollbars --window-size="$width",900 --virtual-time-budget=4000 --dump-dom "file://$copy" 2>/dev/null)
      info=$(printf '%s' "$dom" | grep -o 'data-check="[^"]*"' | head -1 | sed -e 's/data-check="//' -e 's/"$//' -e 's/&quot;/"/g')
      height=$(printf '%s' "$info" | sed -n 's/.*"h":\([0-9]*\).*/\1/p')
      sw=$(printf '%s' "$info" | sed -n 's/.*"sw":\([0-9]*\).*/\1/p')
      bad=$(printf '%s' "$info" | sed -n 's/.*"bad":\[\([^]]*\)\].*/\1/p')
      small=$(printf '%s' "$info" | sed -n 's/.*"small":\[\([^]]*\)\].*/\1/p')
      [ "$theme-$width" = light-1280 ] && printf '%s' "$info" > "$out/light-1280.height"
      if [ -z "$height" ]; then fail "$theme $width px: the page did not render"; continue; fi
      "$chrome" --headless --disable-gpu --hide-scrollbars --window-size="$width","$height" --virtual-time-budget=4000 --screenshot="$out/$theme-$width.png" "file://$copy" >/dev/null 2>&1
      case "$theme-$width" in light-1280|dark-360|light-700) tiles "$copy" "$out/$theme-$width" "$width" "$height" ;; esac
      if [ "$sw" -gt "$width" ] || [ -n "$bad" ]; then fail "$theme $width px: content is wider than the page (scroll width $sw): $bad"; else pass "$theme $width px: no sideways overflow, height $height px, $out/$theme-$width.png"; fi
      [ -n "$small" ] && [ "$theme" = light ] && warn "$width px: controls under 44 px tall: $small"
    done
  done
  if [ -n "${CLICK:-}" ]; then
    copy="$out/clicked.html"
    cp "$page" "$copy"
    sel=$(printf '%s' "$CLICK" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g')
    printf '<pre id="demo-click" hidden>%s</pre><script>addEventListener("load",()=>{let n=0;document.getElementById("demo-click").textContent.split(",").forEach(s=>{const e=document.querySelector(s);if(e){e.click();n++}});document.documentElement.setAttribute("data-clicked",n)})</script>\n' "$sel" >> "$copy"
    printf '%s\n' "$probe" >> "$copy"
    dom=$("$chrome" --headless --disable-gpu --hide-scrollbars --window-size=1280,900 --virtual-time-budget=4000 --dump-dom "file://$copy" 2>/dev/null)
    clicked=$(printf '%s' "$dom" | grep -o 'data-clicked="[0-9]*"' | head -1 | tr -dc 0-9)
    want=$(printf '%s' "$CLICK" | awk -F, '{print NF}')
    if [ "${clicked:-0}" = "$want" ]; then pass "clicked $clicked controls, $out/clicked-1280-tile*.png"; else fail "clicked ${clicked:-0} of $want controls: a selector matches nothing"; fi
    info=$(printf '%s' "$dom" | grep -o 'data-check="[^"]*"' | head -1 | sed -e 's/data-check="//' -e 's/"$//' -e 's/&quot;/"/g')
    sw=$(printf '%s' "$info" | sed -n 's/.*"sw":\([0-9]*\).*/\1/p')
    bad=$(printf '%s' "$info" | sed -n 's/.*"bad":\[\([^]]*\)\].*/\1/p')
    if [ "${sw:-0}" -gt 1280 ] || [ -n "$bad" ]; then fail "clicked 1280 px: content is wider than the page (scroll width $sw): $bad"; else pass "clicked 1280 px: no sideways overflow"; fi
    height=$(sed -n 's/.*"h":\([0-9]*\).*/\1/p' "$out/light-1280.height" 2>/dev/null)
    tiles "$copy" "$out/clicked-1280" 1280 "${height:-5000}"
  fi
  echo "Read the tiles of light-1280, dark-360, light-700 and clicked-1280 before you call the page done: $out"
fi
exit $failed
