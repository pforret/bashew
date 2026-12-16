![bash_unit CI](https://github.com/author_username/package_name/workflows/bash_unit%20CI/badge.svg)
![Shellcheck CI](https://github.com/author_username/package_name/workflows/Shellcheck%20CI/badge.svg)
![GH Language](https://img.shields.io/github/languages/top/author_username/package_name)
![GH stars](https://img.shields.io/github/stars/author_username/package_name)
![GH tag](https://img.shields.io/github/v/tag/author_username/package_name)
![GH License](https://img.shields.io/github/license/author_username/package_name)
[![basher install](https://img.shields.io/badge/basher-install-white?logo=gnu-bash&style=flat)](https://www.basher.it/package/)

# package_name

package_description

## 🔥 Usage

```
Program : package_name.sh  by author@email.com
Version : v0.0.1
Purpose : package_description
Usage   : package_name.sh [-h] [-Q] [-V] [-f] [-L <LOG_DIR>] [-T <TMP_DIR>] <action> <input?>
Flags, options and parameters:
    -h|--help        : [flag] show usage [default: off]
    -Q|--QUIET       : [flag] no output [default: off]
    -V|--VERBOSE     : [flag] also show debug messages [default: off]
    -f|--force       : [flag] do not ask for confirmation (always yes) [default: off]
    -L|--LOG_DIR <?> : [option] folder for log files   [default: $HOME/log/package_name]
    -T|--TMP_DIR <?> : [option] folder for temp files  [default: /tmp/package_name]
    <action>         : [choice] action to perform  [options: action1,action2,check,env,install,update]
    <input>          : [parameter] input file/text (optional)
                                  
### TIPS & EXAMPLES
* use package_name action1 to ...
  package_name action1
* use package_name action2 to ...
  package_name action2
* use package_name check to check if this script is ready to execute and what values the options/flags are
  package_name check
* use package_name env to generate an example .env file
  package_name env > .env
* use package_name update to update to the latest version
  package_name update
* use package_name install to install dependencies and set up bash completion
  package_name install
* >>> bash script created with pforret/bashew
* >>> for bash development, also check out pforret/setver and pforret/progressbar
```

## ⚡️ Examples

```bash
> package_name -h 
# get extended usage info
> package_name env > .env
# create a .env file with default values
```

## 🚀 Installation

### with [basher](https://github.com/basherpm/basher) (recommended)

This repo needs no extra packaging: as soon as it is on GitHub, it can be installed with the
[basher](https://github.com/basherpm/basher) package manager, which clones it and puts the script in your `$PATH`.

	$ basher install author_username/package_name

To get a newer version later:

	$ basher upgrade author_username/package_name

### with `git`

	$ git clone https://github.com/author_username/package_name.git
	$ cd package_name
	$ ./package_name.sh install

`install` installs the programs the script requires, links the script into a folder of your `$PATH`
and sets up bash/zsh completion. After a `basher install` you can run it too: it then skips the link, which basher already made.

## 📝 Acknowledgements

* script created with [bashew](https://github.com/pforret/bashew)

&copy; meta_year author_name