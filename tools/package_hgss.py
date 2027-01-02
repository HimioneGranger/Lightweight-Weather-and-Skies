"""Compatibility command. HGSS now uses the standard package."""
from package_release import main

if __name__ == "__main__":
    raise SystemExit(main())
