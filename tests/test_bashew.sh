#!/usr/bin/env bash
# test functions should start with test_
# using https://github.com/pgrange/bash_unit
#  fail
#  assert
#  assert "test -e /tmp/the_file"
#  assert_fails "grep this /tmp/the_file" "should not write 'this' in /tmp/the_file"
#  assert_status_code 25 code
#  assert_equals "a string" "another string" "a string should be another string"
#  assert_not_equals "a string" "a string" "a string should be different from another string"
#  fake ps echo hello world

root_folder="$(cd .. && pwd)"              # tests/.. is root folder
root_script="$root_folder/bashew.sh"       # take largest .sh (in case there are smaller helper .sh scripts present)
template_folder="$(cd ../template && pwd)" # tests/../template is root folder
template_script="$template_folder/script.sh"

test_3_create_normal_script() {
  # script without parameters should give usage info
  local temp_folder current_folder
  temp_folder="./test.$RANDOM"
  current_folder=$(pwd)
  mkdir "$temp_folder"
  cd "$temp_folder" || exit
  assert_status_code 0 "\"$root_script\" -Q -f -n test_script.sh script"
  assert "test -e test_script.sh"
  cd "$current_folder" || exit
  rm -fr "$temp_folder"
}

test_4_script_does_not_overwrite() {
  # an existing file should never be overwritten, also not with -f
  local temp_folder current_folder
  temp_folder="./test.$RANDOM"
  current_folder=$(pwd)
  mkdir "$temp_folder"
  cd "$temp_folder" || exit
  echo "KEEP" > existing.sh
  assert_fails "\"$root_script\" -Q -f -n existing.sh script 2> /dev/null"
  assert_equals "KEEP" "$(cat existing.sh)"
  cd "$current_folder" || exit
  rm -fr "$temp_folder"
}

test_1_show_option_verbose() {
  # script without parameters should give usage info
  assert_equals 1 "$("$template_script" 2>&1 | grep -c "VERBOSE")"
}

test_2_action_check_works() {
  # script without parameters should give usage info
  assert_equals 1 "$("$template_script" check 2>&1 | grep -c "VERBOSE=")"
  assert_equals 1 "$("$template_script" check 2>&1 | grep -c "LOG_DIR=")"
}

test_5_action_env_skips_lowercase_options() {
  # env generates a .env file: command line only flags/options (help, force) are left out
  assert_equals 0 "$("$template_script" env 2>&1 | grep -c -E '^(force|help)=')"
  assert_equals 1 "$("$template_script" env 2>&1 | grep -c "LOG_DIR=")"
  # check still shows everything
  assert_equals 1 "$("$template_script" check 2>&1 | grep -c "force=")"
}

test_6_verbose_masks_secret_values() {
  # with -V the .env values are listed, but passwords/keys/tokens are shown as *****
  local temp_folder current_folder output
  temp_folder="./test.$RANDOM"
  current_folder=$(pwd)
  mkdir "$temp_folder"
  cd "$temp_folder" || exit
  printf 'AMAZON_API_KEY=abc123\nSOURCE_FOLDER=/data\n' > .env
  output="$("$template_script" -V check 2>&1 >/dev/null)"
  assert_equals 1 "$(grep -c 'AMAZON_API_KEY=\*\*\*\*\*' <<< "$output")"
  assert_equals 0 "$(grep -c 'abc123' <<< "$output")"
  assert_equals 1 "$(grep -c 'SOURCE_FOLDER=/data' <<< "$output")"
  cd "$current_folder" || exit
  rm -fr "$temp_folder"
}

test_7_exit_codes() {
  # usage, help and a normal action end with 0; wrong input ends with an error
  assert_status_code 0 "\"$template_script\" > /dev/null 2>&1"
  assert_status_code 0 "\"$template_script\" -h > /dev/null 2>&1"
  assert_status_code 0 "\"$template_script\" check > /dev/null 2>&1"
  assert_status_code 1 "\"$template_script\" --bogus 2> /dev/null"
  assert_status_code 1 "\"$template_script\" bogus_action 2> /dev/null"
}

test_8_exit_code_of_trap() {
  # a script that stops with 'exit 3' keeps that exit code; 'exit 0' shows no error
  local temp_folder
  temp_folder="$(mktemp -d)"
  sed 's/^    do_action1$/    exit 3/' "$template_script" > "$temp_folder/exit3.sh"
  sed 's/^    do_action1$/    exit 0/' "$template_script" > "$temp_folder/exit0.sh"
  chmod +x "$temp_folder"/*.sh
  assert_status_code 3 "\"$temp_folder/exit3.sh\" action1 2> /dev/null"
  assert_equals 1 "$("$temp_folder/exit3.sh" action1 2>&1 | grep -c "ERROR 3")"
  assert_status_code 0 "\"$temp_folder/exit0.sh\" action1"
  assert_equals 0 "$("$temp_folder/exit0.sh" action1 2>&1 | grep -c "ERROR")"
  rm -fr "$temp_folder"
}

test_9_project_does_not_overwrite() {
  # an existing folder is never used for a new project: error, folder untouched
  local temp_folder
  temp_folder="$(mktemp -d)"
  mkdir "$temp_folder/existing"
  echo "KEEP" > "$temp_folder/existing/file.txt"
  assert_status_code 1 "\"$root_script\" -Q -f -n \"$temp_folder/existing\" project 2> /dev/null"
  assert_equals "file.txt" "$(ls "$temp_folder/existing")"
  rm -fr "$temp_folder"
}

