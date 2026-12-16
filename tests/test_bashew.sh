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
  assert_status_code 0 "\"$root_script\" -q -f -n test_script.sh script"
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
  assert_fails "\"$root_script\" -q -f -n existing.sh script 2> /dev/null"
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
