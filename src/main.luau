const cli = require("@batteries/cli")
const fixWallyTypes = require("./fixWallyTypes")
const fs = require("@std/fs")
const logging = require("./logging")
const process = require("@lute/process")

const parser = cli.parser()
parser:add("silent", "flag", { help = "Run in silent mode" })
parser:add("dir", "variadic", { help = "Directories to apply the fixes to (e.g. Packages, roblox_packages)" })
parser:add("string-requires", "flag", { help = "Convert roblox paths to string requires", aliases = { "sr" } })
parser:add("help", "flag", {
	help = "Show this help message.",
	aliases = { "h" },
})
parser:parse({ ... })

if parser:has("help") then
	print("wtf [options] [directories...]")
	parser:help()
	process.exit(0)
end

const silent = parser:has("silent")
logging.silent = silent

const dirs = parser:variadics()
const validDirs = {}

for _, dir in ipairs(dirs) do
	if fs.exists(dir) and fs.type(dir) == "dir" then
		table.insert(validDirs, dir)
	end
end

if #validDirs == 0 then
	logging.error("No valid package directories provided.")
	process.exit(1)
end

for _, path in ipairs(validDirs) do
	fixWallyTypes(path, parser:has("string-requires"))
end

logging.success("Finished types fixing")
