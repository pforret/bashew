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

root_folder="$(cd .. && pwd)" # tests/.. is root folder

setup_suite() {
  rnd_name="P$RANDOM"
  temp_folder="/tmp/bashew/$rnd_name"
  mkdir -p "$temp_folder"
  cp -R "$root_folder"/* "$temp_folder/"

  cd "$temp_folder" || exit
  git init &> /dev/null
  git add . &> /dev/null
  git commit -m "First commit" &> /dev/null
  ./bashew -Q -n "$rnd_name" -f init
  init_status=$?
}

test_1_bashew_init() {
  # the init in setup_suite should have succeeded (a 2nd init would fail: template/ is gone)
  assert_equals 0 "$init_status" "bashew init should exit with 0"
}

test_2_script_exists() {

  assert "test -e ./$rnd_name.sh"
  assert "test -e ./$rnd_name"
}

test_4_env_example_exists() {
  assert "test -e ./.env.example"
}

test_5_bashew_files_are_gone() {
  assert_fails "test -e ./docs" "docs/ should be removed"
  assert_fails "test -e ./mkdocs.yml" "mkdocs.yml should be removed"
  assert_fails "test -e ./CLAUDE.md" "CLAUDE.md should be removed"
  assert_fails "test -e ./template" "template/ should be removed"
  assert_fails "grep -q pforret/bashew CONTRIBUTING.md" "CONTRIBUTING.md should point to the new repo"
}

test_3_script_executes() {
  assert "./$rnd_name"
}

teardown_suite() {
  cd "$root_folder/tests" || exit
  rm -fr "$temp_folder"
}
