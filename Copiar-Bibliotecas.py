from pathlib import Path
import re
import shutil
import subprocess
import sys

binary = Path(sys.argv[1]).resolve()
output = Path(sys.argv[2])
lib_folder = output.parent / "Librerias"
lib_folder.mkdir()
shutil.copy2(binary, output)

def command(*args):
    return subprocess.check_output(args, text=True)

def dependencies(path):
    for line in command("otool", "-L", str(path)).splitlines()[1:]:
        if " (compatibility version" in line:
            yield line.strip().split(" (compatibility version", 1)[0]

def resolve(link, parent):
    if link.startswith("@rpath/"):
        name = link[len("@rpath/"):]
        paths = re.findall(r"^\s*path (.*?) \(offset \d+\)",
                           command("otool", "-l", str(parent)), flags=re.M)
        paths += re.findall(r"^\s*path (.*?) \(offset \d+\)",
                            command("otool", "-l", str(binary)), flags=re.M)
        for root in paths + ["/opt/homebrew/opt/sdl3/lib", "/opt/homebrew/lib"]:
            root = root.replace("@loader_path", str(parent.parent))
            root = root.replace("@executable_path", str(binary.parent))
            candidate = Path(root) / name
            if candidate.is_file():
                return candidate.resolve()
    elif link.startswith("@loader_path/"):
        return (parent.parent / link[len("@loader_path/"):]).resolve(strict=True)
    elif link.startswith("@executable_path/"):
        return (binary.parent / link[len("@executable_path/"):]).resolve(strict=True)
    elif link.startswith("/"):
        return Path(link).resolve(strict=True)
    raise RuntimeError(f"No pude ubicar la biblioteca {link} requerida por {parent.name}")

seen = {}
def relocate(source, target, library=False):
    target.chmod(target.stat().st_mode | 0o200)
    own_id = ""
    if library:
        own_id = command("otool", "-D", str(source)).splitlines()[-1]
        subprocess.run(["install_name_tool", "-id", f"@loader_path/{target.name}", str(target)], check=True)
    for link in dependencies(source):
        if link == own_id or link.startswith(("/usr/lib/", "/System/Library/")):
            continue
        dependency = resolve(link, source)
        name = Path(link).name
        if name not in seen:
            seen[name] = dependency
            destination = lib_folder / name
            shutil.copy2(dependency, destination)
            relocate(dependency, destination, library=True)
        elif seen[name] != dependency:
            raise RuntimeError(f"Dos bibliotecas distintas comparten el nombre {name}")
        new = f"@loader_path/{name}" if library else f"@loader_path/{lib_folder.name}/{name}"
        subprocess.run(["install_name_tool", "-change", link, new, str(target)], check=True)
    subprocess.run(["codesign", "--force", "--sign", "-", str(target)], check=True)

relocate(binary, output)
