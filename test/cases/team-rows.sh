# test/cases/team-rows.sh: the launcher's rows layout: each row a list of its panes' widths (2,1,1 is one pane two
# wide and two one wide), the rows split first, then each row from its left.
# Sourced by test/run.sh after its launcher checks: it has $REPO, $T, $F (the fake kitty and kitten, which log every
# launch), team_in, expect and has to hand. Its own home folder under $T; nothing else is touched.
CASE_EXPECT=3
RH="$T/rows-home"; mkdir -p "$RH" "$T/rows-project"
rows_template() { printf '%s\n' 'pane lead lead -' 'pane b1 builder -' 'pane b2 builder -' 'pane b3 builder -' \
  'pane b4 builder -' 'pane rv reviewer -' 'pane side lead -' "layout rows $1"; }

rows_template "2,1,1 1,1,1,1" >"$T/rows.template"
: >"$F/log"; team_in "$RH" up rows "$T/rows-project" --template "$T/rows.template" >"$T/rows-up.out" 2>&1; rows_r=$?
rows_launches() { grep "^kitten .* launch " "$F/log" | sed -E 's/.*launch --next-to=id:([0-9]+) --location=([a-z]+) --bias=([0-9]+) .*_pane rows ([a-z0-9-]+)$/\1 \2 \3 \4/' | tr '\n' ';'; }
expect "rows: the rows are split first, then each row from its left: a lead two wide beside two panes, four panes below" \
  '[ "$rows_r" = 0 ] && [ "$(rows_launches)" = "1 hsplit 50 b3;1 vsplit 50 b1;3 vsplit 50 b2;2 vsplit 75 b4;5 vsplit 66 rv;6 vsplit 50 side;" ]'

rows_template "2,1 1,1,1,1" >"$T/rows-short.template"
team_in "$RH" up rows-short "$T/rows-project" --template "$T/rows-short.template" >"$T/rows-short.out" 2>&1; rows_s=$?
expect "rows: widths that place another number of panes than the template names are refused before anything is made" \
  '[ "$rows_s" = 1 ] && has "layout rows places 6 panes; the template names 7" "$T/rows-short.out" && [ ! -e "$RH/.local/state/team/rows-short" ]'

rows_template "2,0,1 1,1,1,1" >"$T/rows-zero.template"
team_in "$RH" up rows-zero "$T/rows-project" --template "$T/rows-zero.template" >"$T/rows-zero.out" 2>&1; rows_z=$?
expect "rows: a width that is not a whole number from 1 up is refused, and nothing is made" \
  '[ "$rows_z" = 1 ] && has "a row of layout rows is its panes. widths, such as 2,1,1: 2,0,1" "$T/rows-zero.out" && [ ! -e "$RH/.local/state/team/rows-zero" ]'
