# My dotfiles

## Setup

* `./setup.sh` to install apps, configure fish as the login shell, setup symlinks and apply some macOS settings
* `./setup-shell.sh` to register and select `/opt/homebrew/bin/fish` without pinning a Homebrew version (may prompt for your password)
* `./settings.sh` to apply macOS settings
* `./link_dotfiles.rb` to symlink dotfiles to ~/


Run shell setup regression tests with `python3 -m unittest discover -s tests`.
