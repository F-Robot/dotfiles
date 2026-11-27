# shell/shared/functions.sh: read by BOTH shells.

# gen-ssh-keygen-ed25519 <file name> <comment>: a new ed25519 key pair under ~/.ssh/keys.
gen-ssh-keygen-ed25519() {
  mkdir -p "$HOME/.ssh/keys" && chmod 700 "$HOME/.ssh" "$HOME/.ssh/keys"
  ssh-keygen -t ed25519 -o -a 100 -f "$HOME/.ssh/keys/$1" -C "$2"
}

# gen-ssh-keygen-rsa <file name> <comment>: a new 4096-bit RSA key pair under ~/.ssh/keys.
gen-ssh-keygen-rsa() {
  mkdir -p "$HOME/.ssh/keys" && chmod 700 "$HOME/.ssh" "$HOME/.ssh/keys"
  ssh-keygen -t rsa -o -a 100 -b 4096 -f "$HOME/.ssh/keys/$1" -C "$2"
}
