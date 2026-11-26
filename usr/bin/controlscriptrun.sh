#!/usr/bin/bash

set -u

[ -t 0 ] || exec </dev/tty

# --- Configuration ---------------------------------------------------------

COMMANDS=("create" "createfile" "add" "addfile" "touch"
          "delete" "rm" "remove" "move" "mv" "copy" "cp" "rename"
          "write" "linux" "sh" "folder" "adddir" "addfolder" "mkdir"
          "#value" "display" "echo" "output" "out" "if" "calculate"
          "cycle" "while" "ckrnl")

SCRIPT=""
ROOT_MODE=false
LINE_NUM=0
VALUE=""
VALUE_NUM=""
ROOT=false

# --- Argument parsing ------------------------------------------------------

if [ "$#" -lt 2 ]; then
	echo "Error: Usage: controlscriptrun.sh -f|-Rf <script-file>" >&2
	exit 1
fi

MODE="$1"
SCRIPT="$2"

if [ "$MODE" != "-f" ] && [ "$MODE" != "-Rf" ]; then
	echo "Error: Unknown mode '$MODE'. Use -f or -Rf." >&2
	exit 1
fi

if [ ! -f "$SCRIPT" ] || [ ! -r "$SCRIPT" ]; then
	echo "Error: '$SCRIPT': No such file or file not readable" >&2
	exit 1
fi

if [ "$MODE" = "-Rf" ]; then
	ROOT_MODE=true
fi

# --- Levenshtein distance --------------------------------------------------

levenshtein_distance() {
	local left="$1"
	local right="$2"
	local i j
	local left_len=${#left}
	local right_len=${#right}

	declare -A distance=()

	for ((i = 0; i <= left_len; i++)); do
		distance["$i,0"]=$i
	done

	for ((j = 0; j <= right_len; j++)); do
		distance["0,$j"]=$j
	done

	for ((i = 1; i <= left_len; i++)); do
		for ((j = 1; j <= right_len; j++)); do
			if [ "${left:i-1:1}" = "${right:j-1:1}" ]; then
				distance["$i,$j"]=${distance[$((i-1)),$((j-1))]}
			else
				local deletion=$((distance[$((i-1)),$j] + 1))
				local insertion=$((distance[$i,$((j-1))] + 1))
				local substitution=$((distance[$((i-1)),$((j-1))] + 1))

				local minimum=$deletion
				(( insertion < minimum )) && minimum=$insertion
				(( substitution < minimum )) && minimum=$substitution
				distance["$i,$j"]=$minimum
			fi
		done
	done

	echo "${distance[$left_len,$right_len]}"
}

# --- Typo correction -------------------------------------------------------

ask_command_correction() {
	local typed="$1"
	local candidate
	local best_candidate=""
	local best_distance=999999
	local distance

	for candidate in "${COMMANDS[@]}"; do
		distance=$(levenshtein_distance "$typed" "$candidate")
		if (( distance < best_distance)); then
			best_distance=$distance
			best_candidate=$candidate
		fi
	done

	local threshold=2
	(( ${#typed} <= 4 )) && threshold=1

	if [ -n "$best_candidate" ] && (( best_distance <= threshold)); then
		echo "Error: Unknown command '$typed' on line $LINE_NUM." >&2
		printf "Did you mean '%s'? [y/N]: " "$best_candidate" >&2
		IFS= read -r answer </dev/tty

		case "$answer" in
			y|Y|yes|YES)
				CMD="$best_candidate"
				return 0
				;;
			*)
				echo "Command not corrected." >&2
				return 1
				;;
		esac
	fi

	echo "Error: Unknown command '$typed' on line $LINE_NUM." >&2
	return 1
}

ask_utility_correction() {
	local typed="$1"
	local utility_file candidate
	local best_candidate=""
	local best_distance=999999
	local distance
	local threshold=2
	local answer

	# Look up installed utility names from their .cutil files.
	for utility_file in /ckrnl/utils/*.cutil; do
		[ -f "$utility_file" ] || continue
		candidate="${utility_file##*/}"
		candidate="${candidate%.cutil}"

		distance=$(levenshtein_distance "$typed" "$candidate")
		if (( distance < best_distance )); then
			best_distance=$distance
			best_candidate=$candidate
		fi
	done

	(( ${#typed} <= 4 )) && threshold=1

	# No sufficiently close utility name: let the caller report unknown command.
	if [ -z "$best_candidate" ] || (( best_distance > threshold )); then
		return 1
	fi

	printf "Did you mean utility '%s'? [y/N]: " "$best_candidate" >&2
	if ! IFS= read -r answer </dev/tty; then
		return 1
	fi

	case "$answer" in
		y|Y|yes|YES)
			CMD="$best_candidate"
			return 0
			;;
		*)
			return 1
			;;
	esac
}

ask_argument_correction() {
	local typed="$1"
	local candidates=("$@")
	unset "candidates[0]"

	local candidate
	local best_candidate=""
	local best_distance=999999
	local distance

	for candidate in "${candidates[@]}"; do
		distance=$(levenshtein_distance "$typed" "$candidate")
		if (( distance < best_distance)); then
			best_distance=$distance
			best_candidate=$candidate
		fi
	done

	local threshold=2
	if (( ${#typed} <= 4)); then
		threshold=1
	fi

	if [ -n "$best_candidate" ] && (( best_distance <= threshold)); then
		printf "Did you mean argument '%s'? [y/N]: " "$best_candidate" >&2
		local answer
		IFS= read -r answer
		case "$answer" in
			y|Y|yes|YES)
				echo "$best_candidate"
				return 0
				;;
		esac
	fi

	return 1
}

# Split text while supporting both unquoted and double-quoted arguments.
# Example:
#   display "Hello!"
#   displa y"Hello!"
#
# This parser intentionally supports shell-safe word/quote parsing without eval.
parse_arguments() {
	PARSED_ARGS=()
	local input="$1"
	local word=""
	local quote=""
	local escaped=false
	local char

	while [ -n "$input" ]; do
		char="${input:0:1}"
		input="${input:1}"

		if $escaped; then
			word+="$char"
			escaped=false
		elif [ "$char" = "\\" ] && [ "$quote" != "'" ]; then
			escaped=true
		elif [ -n "$quote" ]; then
			if [ "$char" = "$quote" ]; then
				quote=""
			else
				word+="$char"
			fi
		elif [ "$char" = "'" ] || [ "$char" = '"' ]; then
			quote="$char"
		elif [[ "$char" =~ [[:space:]] ]]; then
			if [ -n "$word" ]; then
				PARSED_ARGS+=("$word")
				word=""
			fi
		else
			word+="$char"
		fi
	done

	if [ -n "$quote" ]; then
		echo "Error: Line $LINE_NUM: unterminated quote." >&2
		PARSE_ERROR=true
		return 1
	fi

	if [ -n "$word" ]; then
		PARSED_ARGS+=("$word")
	fi

	PARSE_ERROR=false
	return 0
}

# --- GUI detection ---------------------------------------------------------

first_line=$(head -n 1 "$SCRIPT" 2>/dev/null || true)
case "$first_line" in
	*"#csgui"*)
		if $ROOT_MODE; then
			exec sudo controlgui "$SCRIPT"
		else
			exec controlgui "$SCRIPT"
		fi
		;;
esac

# --- Command execution -----------------------------------------------------

execute_command() {
	local CMD="$1"
	local ARG_COUNT="${#PARSED_ARGS[@]}"
	local ARG1="${PARSED_ARGS[0]-}"
	local ARG2="${PARSED_ARGS[1]-}"
	local ARG3="${PARSED_ARGS[2]-}"
	local ARG4="${PARSED_ARGS[3]-}"
	local ARGUMENT=""

	if (( ARG_COUNT > 0)); then
		printf -v ARGUMENT '%q ' "${PARSED_ARGS[@]}"
		ARGUMENT="${ARGUMENT% }"
	fi

	if [ "$CMD" = "ckrnl" ]; then
		ROOT=true
	fi

	case "$CMD" in
		create|createfile|add|addfile|touch)
			if [ -z "$ARG1" ]; then
				echo "Error: Line $LINE_NUM: create needs a file name." >&2
				return 1
			fi
			if $ROOT_MODE; then
				sudo touch -- "$ARG1"
			else
				touch -- "$ARG1"
			fi
			if [ $? -eq 0 ]; then
				echo "Added new file: $ARG1"
			else
				echo "Error: Could not add file '$ARG1'" >&2
			fi
			;;

		folder|adddir|addfolder|mkdir)
			if [ -z "$ARG1" ]; then
				echo "Error: Can't create folder ' ', the name is empty." >&2
				return 1
			fi
			if $ROOT_MODE; then
				sudo mkdir -p -- "$ARG1"
			else
				mkdir -p -- "$ARG1"
			fi
			if [ $? -eq 0 ]; then
				echo "Added a folder: $ARG1"
			else
				echo "Error: Could not add a folder '$ARG1'" >&2
			fi
			;;

		delete|rm|remove)
			if [ -z "$ARG1" ]; then
				echo "Error: Line $LINE_NUM: delete needs a file or directory." >&2
				return 1
			fi
			if $ROOT_MODE; then
				sudo rm -rf -- "$ARG1"
			else
				rm -rf -- "$ARG1"
			fi
			if [ $? -eq 0 ]; then
				echo "Deleted file/directory: $ARG1"
			else
				echo "Error: Could not delete '$ARG1'" >&2
			fi
			;;

		move|mv)
			if [ -z "$ARG1" ] || [ -z "$ARG2" ]; then
				echo "Error: Line $LINE_NUM: move needs source and destination." >&2
				return 1
			fi
			if $ROOT_MODE; then
				sudo mv -- "$ARG1" "$ARG2"
			else
				mv -- "$ARG1" "$ARG2"
			fi
			if [ $? -eq 0 ]; then
				echo "Moved '$ARG1' to '$ARG2'"
			else
				echo "Error: Could not move '$ARG1'" >&2
			fi
			;;

		copy|cp)
			if [ -z "$ARG1" ] || [ -z "$ARG2" ]; then
				echo "Error: Line $LINE_NUM: copy needs source and destination." >&2
				return 1
			fi
			if [ "$ARG1" = "-r" ]; then
				ARG1="$ARG2"
				ARG2="${PARSED_ARGS[2]-}"
				if [ -z "$ARG2" ]; then
					echo "Error: Line $LINE_NUM: recursive copy needs source and destination." >&2
					return 1
				fi
			fi
			if $ROOT_MODE; then
				sudo cp -r -- "$ARG1" "$ARG2"
			else
				cp -r -- "$ARG1" "$ARG2"
			fi
			if [ $? -eq 0 ]; then
				echo "Copied: $ARG1 to $ARG2"
			else
				echo "Error: Could not copy '$ARG1' to '$ARG2'" >&2
			fi
			;;

		rename)
			if [ -z "$ARG1" ] || [ -z "$ARG2" ]; then
				echo "Error: Line $LINE_NUM: rename needs old and new names." >&2
				return 1
			fi
			if $ROOT_MODE; then
				sudo mv -- "$ARG1" "$ARG2"
			else
				mv -- "$ARG1" "$ARG2"
			fi
			if [ $? -eq 0 ]; then
				echo "Renamed: $ARG1 to $ARG2"
			else
				echo "Error: Could not rename '$ARG1'" >&2
			fi
			;;

		display|echo|output|out)
			if [ -z "$ARG1" ]; then
				echo "Error: Line $LINE_NUM: display needs text or a flag." >&2
				return 1
			fi

			if [ "$ARG1" = "-d" ] || [ "$ARG1" = "-directory" ]; then
				[ "$ARG1" = "-directory" ] || ARG2="${PARSED_ARGS[1]-}"
				if [ -z "$ARG2" ]; then
					echo "Error: No such directory ' '" >&2
					return 1
				fi
				if [ -d "$ARG2" ]; then
					if $ROOT_MODE; then sudo ls -- "$ARG2"; else ls -- "$ARG2"; fi
				else
					echo "Error: '$ARG2' is not a directory or is unreadable." >&2
				fi
			elif [ "$ARG1" = "-f" ] || [ "$ARG1" = "-file" ]; then
				[ "$ARG1" = "-file" ] || ARG2="${PARSED_ARGS[1]-}"
				if [ -z "$ARG2" ]; then
					echo "Error: No such file ' '" >&2
					return 1
				fi
				if [ -f "$ARG2" ] && [ -r "$ARG2" ]; then
					if $ROOT_MODE; then sudo cat -- "$ARG2"; else cat -- "$ARG2"; fi
				else
					echo "Error: '$ARG2' is not a readable file." >&2
				fi
			else
				# Fuzzy correction for common display flags.
				local corrected
				if [[ "$ARG1" == -* ]]; then
					corrected=$(ask_argument_correction "$ARG1" "-d" "-directory" "-f" "-file" || true)
					if [ -n "$corrected" ]; then
						echo "Using corrected argument: $corrected"
						PARSED_ARGS[0]="$corrected"
						execute_command "$CMD"
						return
					fi
				fi

				local display_text
				printf -v display_text '%s ' "${PARSED_ARGS[@]}"
				printf '%s\n' "${display_text% }"
			fi
			;;

		write)
			if [ -z "$ARG1" ] || [ -z "$ARG2" ]; then
				echo "Error: Line $LINE_NUM: write needs text and a file." >&2
				return 1
			fi
			if [ ! -f "$ARG2" ]; then
				echo "Error: No such text file '$ARG2'." >&2
				return 1
			fi
			if $ROOT_MODE; then
				sudo sh -c 'printf "%s\n" "$1" > "$2"' sh "$ARG1" "$ARG2"
			else
				printf '%s\n' "$ARG1" > "$ARG2"
			fi
			if [ $? -eq 0 ]; then
				echo "Writed text '$ARG1' to '$ARG2'"
			else
				echo "Error: Could not write '$ARG1' to '$ARG2'" >&2
			fi
			;;

		linux|sh)
			if [ -n "$ARG1" ]; then
				if $ROOT_MODE; then
					sudo sh -c "$ARGUMENT"
				else
					sh -c "$ARGUMENT"
				fi
			else
				sed -n '/linux/,/linend/p' "$SCRIPT" > /tmp/ckrnl_linux_exec.sh
				if $ROOT_MODE; then
					sudo sh /tmp/ckrnl_linux_exec.sh
				else
					sh /tmp/ckrnl_linux_exec.sh
				fi
			fi
			;;

		cycle|while)
			local cycle_count="$ARG1"

			if [ "$cycle_count" = "forever" ]; then
				sed -n '/cycle[[:space:]]*forever/,/done/p' "$SCRIPT" \
					> /tmp/ckrnl_cycle_forever.cs
				while true; do
					if $ROOT_MODE; then
						sudo controlscriptrun.sh -f /tmp/ckrnl_cycle_forever.cs
					else
						controlscriptrun.sh -f /tmp/ckrnl_cycle_forever.cs
					fi
				done
			elif [[ "$cycle_count" =~ ^[0-9]+$ ]]; then
				sed -n "/cycle[[:space:]]*$cycle_count/,/done/p" "$SCRIPT" \
					> /tmp/ckrnl_cycle.cs
				for ((i = 1; i <= cycle_count; i++)); do
					if $ROOT_MODE; then
						sudo controlscriptrun.sh -f /tmp/ckrnl_cycle.cs
					else
						controlscriptrun.sh -f /tmp/ckrnl_cycle.cs
					fi
				done
			else
				echo "Error: Line $LINE_NUM: cycle count must be a number or 'forever'." >&2
			fi
			;;

		"#value")
			if [ -z "$ARG1" ] || [ -z "$ARG2" ]; then
				echo "Error: Line $LINE_NUM: #value needs a name and value." >&2
				return 1
			fi
			VALUE="$ARG1"
			VALUE_NUM="$ARG2"
			echo "$VALUE=$VALUE_NUM"
			;;

		if)
			if [ -z "$ARG1" ] || [ -z "$ARG2" ] || [ -z "$ARG3" ] || [ -z "$ARG4" ]; then
				echo "Error: Line $LINE_NUM: incomplete if statement." >&2
				return 1
			fi
			if [ "$ARG3" != "!" ] && [ "$ARG4" = "=" ] && [ "$ARG2" = "$ARG1" ]; then
				sed -n '/if[[:space:]]*\[/,/ifend/p' "$SCRIPT" > /tmp/ckrnl_if.cs
				if $ROOT_MODE; then
					sudo controlscriptrun.sh -f /tmp/ckrnl_if.cs
				else
					controlscriptrun.sh -f /tmp/ckrnl_if.cs
				fi
			fi
			;;

		calculate)
			if [ -z "$ARG1" ] || [ -z "$ARG2" ] || [ -z "$ARG3" ]; then
				echo "Error: Line $LINE_NUM: calculate needs an expression." >&2
				return 1
			fi

			local calculate_expression="$ARG1 $ARG2 $ARG3"
			local allowed_re='^[0-9[:space:]+*/%()\-]+$'

			if [[ "$calculate_expression" =~ $allowed_re ]]; then
				local answer
				answer=$((calculate_expression))
				echo "$answer"
			else
				echo "Error: Line $LINE_NUM: invalid calculate expression." >&2
			fi
			;;

		*)
			# This branch is reached only if a command was unknown.
			return 1
			;;
	esac
}

execute_utility() {
	local utility_name="$1"
	local entered_name="$2"
	local raw_args

	# Keep the original argument text for the utility's cmd.cs file.
	raw_args="${LINE_CLEAN#"$entered_name"}"
	raw_args="${raw_args#"${raw_args%%[![:space:]]*}"}"

	if $ROOT_MODE; then
		printf '%s\n' "$raw_args" |
			sudo tee "/ckrnl/installed_util/${utility_name}/cmd.cs" >/dev/null
	else
		printf '%s\n' "$raw_args" \
			> "/ckrnl/installed_util/${utility_name}/cmd.cs"
	fi

	if [ ! -f "/ckrnl/installed_util/${utility_name}/start_sh" ]; then
		if $ROOT_MODE; then
			sudo controlscriptrun.sh -f \
				"/ckrnl/installed_util/${utility_name}/util_start.cs"
		else
			controlscriptrun.sh -f \
				"/ckrnl/installed_util/${utility_name}/util_start.cs"
		fi
	else
		if $ROOT_MODE; then
			sudo sh "/ckrnl/installed_util/${utility_name}/util_start_sh.sh" \
				"${PARSED_ARGS[@]}"
		else
			sh "/ckrnl/installed_util/${utility_name}/util_start_sh.sh" \
				"${PARSED_ARGS[@]}"
		fi
	fi
}

# --- Main script loop ------------------------------------------------------

LINE_NUM=0

while IFS= read -r LINE || [ -n "$LINE" ]; do
	LINE_NUM=$((LINE_NUM + 1))
	LINE_CLEAN="${LINE//$'\r'/}"

	# Skip blank lines and comments.
	if [[ "$LINE_CLEAN" =~ ^[[:space:]]*$ ]]; then
		continue
	fi
	if [[ "$LINE_CLEAN" =~ ^[[:space:]]*\# ]]; then
		continue
	fi

	PARSE_ERROR=false
	parse_arguments "$LINE_CLEAN"
	if $PARSE_ERROR; then
		continue
	fi

	if (( ${#PARSED_ARGS[@]} == 0)); then
		continue
	fi

	CMD="${PARSED_ARGS[0]}"
	for ((i = 0; i < ${#PARSED_ARGS[@]}; i++)); do
		eval "ARG$((i+1))=\"\${PARSED_ARGS[$i]}\""
	done
	ARG_COUNT=${#PARSED_ARGS[@]}
	if (( ARG_COUNT > 0)); then
		PARSED_ARGS=("${PARSED_ARGS[@]:1}")
	fi
	ARG_COUNT=${#PARSED_ARGS[@]}
	CMD_FOUND=false

	for known_command in "${COMMANDS[@]}"; do
		if [ "$CMD" = "$known_command" ]; then
			CMD_FOUND=true
			execute_command "$CMD"
			break
		fi
	done

	if $CMD_FOUND; then
		continue
	fi

	# Exact custom utility name.
	if [ -f "/ckrnl/utils/${CMD}.cutil" ]; then
		execute_utility "$CMD" "$CMD"
		continue
	fi

	# Try built-in command correction first.
	ORIGINAL_CMD="$CMD"
	if ask_command_correction "$ORIGINAL_CMD"; then
		CMD_FOUND=false
		for known_command in "${COMMANDS[@]}"; do
			if [ "$CMD" = "$known_command" ]; then
				CMD_FOUND=true
				execute_command "$CMD"
				break
			fi
		done
		continue
	fi

	# Then try installed utility names.
	if ask_utility_correction "$ORIGINAL_CMD"; then
		execute_utility "$CMD" "$ORIGINAL_CMD"
		continue
	fi

	echo "Error: No such command or utility '$ORIGINAL_CMD' on line $LINE_NUM." >&2
done < "$SCRIPT"

# Temporary generated files are intentionally left intact.
exit 0
