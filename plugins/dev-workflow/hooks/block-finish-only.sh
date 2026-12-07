#!/usr/bin/env bash
# PreToolUse hook for Bash and Monitor: denies a subagent the scripts its repo runs only at Finish, where the main agent
# runs them once for the whole branch. The repo lists them in .claude/finish-only.txt, one script path per line, # for a
# comment; a script is matched by its file name. No list, nothing denied. Reading or searching such a script is let through.
set -euo pipefail

input=$(cat)
[ -n "$(jq -r '.agent_id // empty' <<<"$input")" ] || exit 0
root=$(git -C "$(jq -r '.cwd // "."' <<<"$input")" rev-parse --show-toplevel 2>/dev/null) || exit 0
list="$root/.claude/finish-only.txt"
[ -f "$list" ] || exit 0

script=$(jq -r '.tool_input.command // empty' <<<"$input" | FINISH_ONLY="$list" perl -0777 -ne '
  open my $list, "<", $ENV{FINISH_ONLY} or exit;
  local $/ = "\n";
  my @names = map { s/^\s+|\s+$//g; m{([^/]+)$} && !/^#/ ? quotemeta $1 : () } <$list>;
  exit unless @names;
  my $names = join "|", @names;
  # Heredoc bodies and quoted strings are data, except a quoted path, which can be the command.
  s/(<<-?[ \t]*([\x27"]?)(\w+)\2[^\n]*)\n.*?\n[ \t]*\3(?=\n|$)/$1/gs;
  s/\x27([^\x27]*)\x27|"((?:\\.|[^"\\])*)"/my $s = $1 \/\/ $2; $s =~ m{^[\w.\/\$\{\}~-]+$} ? $s : "_"/ges;
  # What may stand between the start of a command and the script it runs. `bash -n` only parses.
  my $before = qr/(?:\w+=\S*|env|bash|sh|zsh|exec|command|nohup|nice|time|g?timeout|caffeinate|if|then|else|do|while|until|!|\{|\d+[smhd]?|-(?!n\s)\S+)\s+/;
  print $1 if m{(?:^|[\n;&|(`])\s*$before*(?:[^\s;&|()<>]*/)?($names)(?=[\s;&|()<>`]|$)};
')
[ -n "$script" ] || exit 0

jq -n --arg script "$script" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: "Blocked: \($script) runs once, at Finish, by the main agent (.claude/finish-only.txt). Run the per-change check instead: the tests your change touches, by name. When those are green your work is done; report it."
  }
}'
