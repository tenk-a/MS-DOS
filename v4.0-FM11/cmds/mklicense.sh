#!/bin/sh
# mklicense.sh OUT NAME LICENSE FILE ...: one Shift-JIS text, the list "NAME: LICENSE" and every license text (sjis:FILE = Shift-JIS)
set -e
out=$1
shift
bar=------------------------------------------------------------------------
{
	printf 'The software on this disk and its licenses\n\n'
	n=$#
	i=0
	while [ $i -lt $n ]; do
		printf '  %s: %s\n' "$1" "$2"
		set -- "$@" "$1" "$2" "$3"
		shift 3
		i=$((i + 3))
	done
	while [ $# -gt 0 ]; do
		printf '\n%s\n%s: %s\n%s\n' "$bar" "$1" "$2" "$bar"
		case $3 in
		sjis:*) iconv -f CP932 -t UTF-8 "${3#sjis:}" ;;
		*) cat "$3" ;;
		esac | tr -d '\r' | awk 'NF { f = 1 } f { l[n++] = $0 }
			END { while (n > 0 && l[n - 1] ~ /^[ \t]*$/) n--
			      if (n > 0) { sub(/^[ \t]+/, "", l[0]); sub(/[ \t]+$/, "", l[n - 1]) }
			      for (i = 0; i < n; i++) print l[i] }'
		shift 3
	done
} | iconv -f UTF-8 -t CP932 | sed 's/$/\r/' > "$out"
