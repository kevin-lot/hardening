# The findings of rule shell in the options of the commands: a short option, and options that are not
# in alphabetical order. Each line has a file, a line and the words of a command, with tabs.
# shell.sh writes these lines from the tree of shfmt.

BEGIN {
  FS = "\t"
  # The tools without a long form for their options, on Linux or on BSD. set has only -o.
  add(no_long, "actionlint adb awk bash chmod comm convert crontab dash dig emulator ffmpeg")
  add(no_long, "ffprobe find fusermount fusermount3 host ifconfig ip jarsigner java jps")
  add(no_long, "jstack keytool ksh lsof magick mkdir nc openssl perl pidof ping ps python")
  add(no_long, "python3 rm rpmbuild ruby scp seq sftp sh sqlite3 ssh ssh-add ssh-agent")
  add(no_long, "ssh-copy-id ssh-keygen ssh-keyscan tcpdump tmux tput unzip xprop xset xxd zsh")
  add(no_long, "[ . bind builtin cd command compgen complete declare dirs disown echo enable")
  add(no_long, "eval exec exit export fc getopts hash history jobs kill let local mapfile")
  add(no_long, "popd printf pushd pwd read readarray readonly return shopt source suspend")
  add(no_long, "test trap type typeset ulimit umask unalias unset wait")
  add(no_long_option, "cut:-F git:-C git:-G git:-I git:-L git:-O git:-R git:-S git:-X git:-b")
  add(no_long_option, "git:-c git:-d git:-e git:-x git:-z grep:-I install:-D ls:-1 ls:-C ls:-S")
  add(no_long_option, "ls:-c ls:-l ls:-t ls:-u ls:-x mktemp:-t set:-o tee:-p time:-p touch:-a")
  add(no_long_option, "touch:-m touch:-t")
  # The place of their options has a meaning. A subcommand comes after its command.
  add(positional, "[ convert ffmpeg find git:rev-parse java keytool magick perl python python3 test")
  # They start a program: after a word, the options can be those of the program.
  add(runners, "bash dart dbus-run-session docker flock jbang mise npm npx podman setsid sh systemd-run uv")
  add(runners, "xvfb-run zsh")
  # The options before the subcommand are apart from those after it.
  add(subcommands, "adb apt-get cargo dart dnf docker flutter gh git mise npm podman systemctl")
  add(takes_value, "adb:-s docker:--context env:--chdir env:--unset git:-C git:-c mise:--cd")
  add(takes_value, "mise:--env nice:--adjustment sudo:--group sudo:--user time:--format")
  add(takes_value, "time:--output timeout:--kill-after timeout:--signal xargs:--arg-file")
  add(takes_value, "xargs:--delimiter xargs:--max-args xargs:--max-chars xargs:--max-procs")
  # The command in their arguments has its own options.
  add(wrappers, "command env exec nice nohup sudo time timeout xargs")
}

# A script with no command gives an empty line.
NF < 3 { next }

# The marks of a new file. A mark is for all the lines that a `\` joins: no comment can be between them.
$1 != file {
  file = $1
  split("", kept)
  for (count = 1; (getline text <file) > 0; count++) {
    if (text ~ /^[[:space:]]*# options-check: keep/ || (count in kept && text ~ /\\$/)) kept[count + 1] = 1
  }
  close(file)
}

!($2 in kept) { check(3) }

function add(set, names, list, count, i) {
  count = split(names, list, " ")
  for (i = 1; i <= count; i++) set[list[i]] = 1
}

# Checks the command whose name is the word at first.
function check(first, command, i, in_command, last, name, word) {
  command = $first
  sub(/^.*\//, "", command)
  # The name comes from a variable: its options are not known.
  if (command == "") return
  in_command = !(command in subcommands)
  last = ""
  for (i = first + 1; i <= NF; i++) {
    word = $i
    if (word == "--") {
      if (command == "mise") check(i + 1)
      return
    }
    if (word !~ /^--?[A-Za-z0-9]/) {
      if (command in wrappers && word !~ /=/ && !(command == "timeout" && word ~ /^[0-9]/)) {
        check(i)
        return
      }
      if (!in_command) {
        in_command = 1
        last = ""
        if ((command ":" word) in positional) command = command ":" word
      }
      if (command in runners) last = ""
      continue
    }
    check_length(command, word)
    name = option_name(word)
    if (!(command in positional) && last != "" && name < option_name(last)) {
      printf "  %s:%s: `%s` comes before `%s`\n", $1, $2, shown(word), shown(last)
      return
    }
    last = word
    if ((!in_command || command in wrappers) && (command ":" word) in takes_value) i++
  }
}

# Reports a short option that has a long form.
function check_length(command, word) {
  if (word ~ /^--/ || command in no_long || (command ":" word) in no_long_option) return
  printf "  %s:%s: `%s %s`: write the long form\n", $1, $2, command, word
}

# The name that gives the order: without the dashes, the value and the case.
function option_name(word) {
  sub(/^--?/, "", word)
  sub(/=.*/, "", word)
  return tolower(word)
}

function shown(word) {
  sub(/=.*/, "", word)
  return word
}
