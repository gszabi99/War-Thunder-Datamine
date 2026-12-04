options gen2

module command_line shared public





require strings
require fio_core

















def get_das_exe() : string {
    let args <- get_command_line_arguments()
    if (empty(args)) return ""
    var exe = args[0]
    if (find(exe, "/") < 0 && find(exe, "\\") < 0) {
        let self_path = get_executable_path()
        if (!empty(self_path)) {
            exe = self_path
        }
    }
    exe = replace(exe, "\\", "/")
    let last_slash = rfind(exe, "/")
    let dir = last_slash >= 0 ? slice(exe, 0, last_slash + 1) : ""
    let windows = get_platform_name() == "windows"
    let result = windows ? replace("{dir}daslang.exe", "/", "\\") : "{dir}daslang"
    if (fexist(result)) return result
    let self = get_full_file_name(args[0])
    if (fexist(self)) return self
    if (windows && fexist("{self}.exe")) return "{self}.exe"
    return args[0]
}
