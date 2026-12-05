from pathlib import Path

path = Path("source/SnakeEngineStandalone/scripts/validate_source.py")
text = path.read_text()
old = 'require("android.permission.INTERNET" not in permission_names, "Standalone app should not request in-app Internet permission")'
new = 'require("android.permission.INTERNET" in permission_names, "Activation requires Android Internet permission")'
if old not in text and new not in text:
    raise SystemExit("Expected network-permission validation rule was not found")
path.write_text(text.replace(old, new))
