import os


def extract_go_directive(directory):
    """
    Extracts the go directive from a module directory. This needs to be included
    in the modules.txt to allow use of new go features.

    See https://go.dev/ref/mod#go-mod-file-go
    """
    go_mod_filename = os.path.join(directory, "go.mod")
    if not os.path.exists(go_mod_filename):
        return None

    with open(go_mod_filename, encoding="utf-8") as f:
        go_mod = f.read()

    for l in go_mod.splitlines():
        if l.startswith("go "):
            return l

    return None


def append_modules_txt(
    directory, module_path, version, explicit_modules, replacements
):
    """
    Append this module to the vendor/modules.txt file. The file format is not documented,
    so this function tries to mimic what go itself does.
    """

    orig_module, orig_version = replacements.get(
        (module_path, version), (module_path, version)
    )

    vendor_dir = os.path.join(directory, "vendor")
    modules_txt = os.path.join(vendor_dir, "modules.txt")
    module_dir = os.path.join(vendor_dir, orig_module)

    go_version = extract_go_directive(module_dir)

    explicit = orig_module in explicit_modules

    with open(modules_txt, "a", encoding="utf-8") as file:
        if explicit:
            if (orig_module, orig_version) != (module_path, version):
                print(
                    f"# {orig_module} {orig_version} => {module_path} {version}",
                    file=file,
                )
            else:
                print(f"# {module_path} {version}", file=file)

            if go_version:
                print(f"## explicit; {go_version}", file=file)
            else:
                print("## explicit", file=file)
        else:
            print(f"# {module_path}", file=file)

        for path, dirs, files in os.walk(module_dir):
            # Skip .git directories for now, eventually we want to stop staging them altogether
            if ".git" in dirs:
                dirs.remove(".git")
            # os.walk() is not guaranteed to return elements in a deterministic order
            dirs.sort()
            if "go.mod" in files or any(f.endswith(".go") for f in files):
                print(os.path.relpath(path, vendor_dir), file=file)


def parse_go_mod(directory):
    """
    Parse the go.mod in the given directory and return the modules are
    explicitly needed
    """
    go_mod = os.path.join(directory, "go.mod")
    explicit_modules = {}
    replacements = {}

    with open(go_mod, encoding="utf-8") as f:
        for line in f:
            parts = line.split()
            if len(parts) > 1 and parts[1].startswith("v"):
                explicit_modules[parts[0]] = parts[1]

            # Four variants are possible, we only support the first one for now
            # replace module-path module-version => replacement-path replacement-version
            # replace module-path => replacement-path replacement-version
            # replace module-path module-version => local-path
            # replace module-path => local-path
            if len(parts) > 3 and parts[0] == "replace":
                if len(parts) != 6:
                    raise SourceError(
                        "Unimplemented support for replace directive: " + line
                    )
                replacements[(parts[4], parts[5])] = (parts[1], parts[2])

    return explicit_modules, replacements
