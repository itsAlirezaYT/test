#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

BINARY_NAME="a.bin"
EXPECTED_PY_MAJMIN="3.12"
INSTALL_DIR="$HOME/.local/bin"

PREFIX_DIR="${PREFIX:-/data/data/com.termux/files/usr}"
LIB_DIR="$PREFIX_DIR/lib"
WRAPPER_NAME="${BINARY_NAME%.*}"
WRAPPER_PATH="$INSTALL_DIR/$WRAPPER_NAME"
THIS_DIR="$(pwd)"

pkg_install_if_missing() {
  local pkg="$1"
  if ! dpkg -s "$pkg" >/dev/null 2>&1; then
    pkg install -y "$pkg"
  fi
}

ensure_basics() {
  pkg update -y
  pkg_install_if_missing python
  pkg_install_if_missing coreutils
  mkdir -p "$INSTALL_DIR"
}

ensure_libpython_for_binary() {
  local bin_path="$THIS_DIR/$BINARY_NAME"
  if [[ ! -f "$bin_path" ]]; then
    echo "Binary not found: $bin_path"
    exit 1
  fi
  local want_so="libpython${EXPECTED_PY_MAJMIN}.so.1.0"
  if [[ ! -f "$LIB_DIR/$want_so" ]]; then
    if [[ -f "$LIB_DIR/libpython${EXPECTED_PY_MAJMIN}.so" ]]; then
      ( cd "$LIB_DIR" && ln -sf "libpython${EXPECTED_PY_MAJMIN}.so" "$want_so" )
    else
      local any_py; any_py="$(ls "$LIB_DIR"/libpython*.so 2>/dev/null | head -n1 || true)"
      if [[ -n "${any_py:-}" ]]; then
        ( cd "$LIB_DIR" && ln -sf "$(basename "$any_py")" "$want_so" )
      else
        echo "No libpython found"
        exit 1
      fi
    fi
  fi
  install -m 0755 "$bin_path" "$INSTALL_DIR/$BINARY_NAME"
  cat > "$WRAPPER_PATH" <<EOF
#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail
export LD_LIBRARY_PATH="\${PREFIX:-/data/data/com.termux/files/usr}/lib:\${LD_LIBRARY_PATH:-}"
exec "$INSTALL_DIR/$BINARY_NAME" "\$@"
EOF
  chmod +x "$WRAPPER_PATH"
  if ! printf "%s" "$PATH" | tr ':' '\n' | grep -qx "$INSTALL_DIR"; then
    export PATH="$INSTALL_DIR:$PATH"
    echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.bashrc"
  fi
}

run_binary() {
  "$WRAPPER_PATH" "$@"
}

main() {
  ensure_basics
  ensure_libpython_for_binary
  run_binary "$@"
}

main "$@"
