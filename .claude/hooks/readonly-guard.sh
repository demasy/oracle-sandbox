#!/bin/bash
# PreToolUse hook for Bash on read-only roles. Default-deny with an allow-list of read-only commands.
# Defence in depth: disallowedTools and the permission rules are the primary barrier.
exec python3 -c '
import json, re, shlex, sys
try:
    data = json.load(sys.stdin)
except Exception:
    print("readonly-guard: unreadable hook input, blocking", file=sys.stderr); sys.exit(2)
cmd = (data.get("tool_input", {}) or {}).get("command", "")
def block(why):
    print("readonly-guard: blocked (%s): %s" % (why, cmd[:120]), file=sys.stderr); sys.exit(2)
if not cmd.strip():
    sys.exit(0)
# no command substitution, backticks or redirects to files (allow 2>&1 and >/dev/null)
stripped = cmd.replace("2>&1", "").replace(">/dev/null", "").replace("2>/dev/null", "")
if "`" in stripped or "$(" in stripped or ">" in stripped or "<(" in stripped:
    block("substitution or redirect")
SIMPLE = {"ls","cat","head","tail","wc","grep","rg","sort","uniq","cut","pwd","date","stat","file","diff","jq","basename","dirname","echo","printf","true","test","[","tr","nl","realpath","which","command","xargs-no"}
GIT = {"diff","log","show","status","ls-files","check-ignore","blame","rev-parse","grep","shortlog","describe","cat-file","ls-tree","remote","branch","tag"}
DOCKER = {"ps","logs","inspect","images","version","info","stats","top","port"}
EXEC_OK = {"ls","cat","grep","head","tail","wc","stat","find"}
for seg in re.split(r"&&|\|\||;|\|", stripped):
    seg = seg.strip()
    if not seg:
        continue
    try:
        w = shlex.split(seg)
    except ValueError:
        block("unparsable")
    while w and re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", w[0]):
        w = w[1:]
    if not w:
        continue
    c = w[0]
    if c in SIMPLE:
        continue
    if c == "sed":
        if "-i" in w or any(a.startswith("-i") for a in w[1:]) or any(re.search(r"(^|;)\s*w\b", a) for a in w[1:]):
            block("sed writes")
        continue
    if c == "find":
        if any(a in ("-exec","-execdir","-delete","-ok","-fprint") for a in w):
            block("find with action")
        continue
    if c == "git":
        sub = next((a for a in w[1:] if not a.startswith("-")), "")
        if sub in GIT and not (sub in ("branch","tag","remote") and any(a in ("-d","-D","-m","-M","add","remove","set-url","rename","-f") for a in w[1:])):
            continue
        block("git subcommand")
    if c == "npm" and w[1:2] == ["test"]:
        continue
    if c == "bash" and w[1:2] == ["-n"]:
        continue
    if c == "node" and w[1:2] == ["-c"]:
        continue
    if c == "docker":
        sub = w[1] if len(w) > 1 else ""
        if sub in DOCKER:
            continue
        if sub == "compose" and w[2:3] == ["config"]:
            continue
        if sub == "exec":
            args = w[2:]
            i = 0
            while i < len(args) and args[i].startswith("-"):
                i += 2 if args[i] in ("-u","--user","-w","--workdir","-e","--env") else 1
            rest = args[i+1:]
            if rest and rest[0] in EXEC_OK and not any(a in ("-exec","-delete") for a in rest):
                continue
            block("docker exec outside read-only forms")
        block("docker subcommand")
    block("command not on the read-only allow-list: " + c)
sys.exit(0)
' 
