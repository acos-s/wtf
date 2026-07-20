--!optimize 2
--!strict
--[[
lute(luau)-based wally package types fixer
supports packages with generics, const, etc.

based off janitor-utilities WallyPackagesTypes script:
https://github.com/howmanysmall/janitor-utilities/blob/main/.lune/Utilities/WallyPackageTypes.luau
]]

const LINK_NAME = "module"
const VALID_EXTENSIONS = {
	luau = true,
	lua = true,
}
const POTENTIAL_LUAU_INITS = {
	"init.luau",
	"init.server.luau",
	"init.client.luau",
	"init.lua",
	"init.server.lua",
	"init.client.lua",
}

const logging = require("./logging")
const newPathResolver = require("./newPathResolver")
const luau = require("@lute/luau")
const fs = require("@std/fs")
const process = require("@std/process")
const path = require("@std/path")
const json = require("@std/json")
const syntax = require("@std/syntax")
const tableext = require("@std/tableext")
const printer = require("@std/syntax/printer")
const parser = require("@std/syntax/parser")
const query = require("@std/syntax/query")
const utils = require("@std/syntax/utils")

type TypeInfo = {
	decl: string,
	ref: string,
}

const function _collectTypes(p: path.Pathlike): { TypeInfo }
	const contents = fs.readFileToString(p)
	const result = parser.parse(contents)

	const q = query.findAllFromRoot(result, function(node): TypeInfo?
		const alias = utils.isStatTypeAlias(node)
		if not (alias and alias.export) then
			return nil
		end

		const name = alias.name.text
		const declGenerics = {}
		const refGenerics = {}
		if alias.generics or alias.genericPacks then
			const genericsClone = table.clone(alias.generics or {})
			const genericPacksClone = table.clone(alias.genericPacks or {})
			const combined = tableext.combine(genericsClone :: any, genericPacksClone :: any) -- meh i don't want to deal with types here. if it works it works

			for _, generic: syntax.CstGenericType | syntax.CstGenericTypePack in ipairs(combined) do
				local gName = generic.name.text

				table.insert(refGenerics, gName)

				if generic.default then
					table.insert(declGenerics, `{gName} = {printer.printNode(generic.default :: any)}`)
				else
					table.insert(declGenerics, gName)
				end
			end
		end

		if #declGenerics > 0 then
			return {
				decl = `{name}<{table.concat(declGenerics, ", ")}>`,
				ref = `{name}<{table.concat(refGenerics, ", ")}>`,
			}
		else
			return { ref = name, decl = name }
		end
	end)

	return query.mapToArray(q, function(v)
		return v
	end) :: { TypeInfo }
end

const function _getMainLuauPath(p: path.Pathlike): (path.Pathlike?, path.Pathlike?)
	if fs.type(p) == "file" then
		return nil, p
	end

	local projectFile = path.join(p, "default.project.json")
	if fs.exists(projectFile) and fs.type(projectFile) == "file" then
		const project = json.deserialize(fs.readFileToString(projectFile))
		const tree: any = (project and type(project) == "table" and (project :: any)["tree"]) or nil

		if tree then
			local treePath = tree["$path"]
			if treePath then
				return _getMainLuauPath(path.join(p, treePath))
			end
		end
	end

	for _, luaSourceContainer in POTENTIAL_LUAU_INITS do
		local luauPath = path.format(path.join(p, luaSourceContainer))
		if fs.exists(luauPath) and fs.type(luauPath) == "file" then
			return p, luauPath
		end
	end

	return nil, nil
end

const function _resolveLinkTargetPath(linkPath: string): string?
	const contents = fs.readFileToString(linkPath)

	const requireInner = string.match(contents, "require%((.-)%)%s*\n")
	if not requireInner then
		logging.error(
			`No require found in '{linkPath}'. Please re-run 'wally install' if you use wally or 'pesde install' if you use pesde 0.7`
		)
		process.exit(1)
		return nil
	end

	const okCompile, bytecode = pcall(luau.compile, `local script = ...\nreturn {requireInner}()`)
	if not okCompile then
		logging.error(`Failed to compile inner require into bytecode for '{linkPath}'`)
		process.exit(1)
		return nil
	end

	const ok1, resolveFunction = pcall(luau.load, bytecode, `resolve {linkPath}`, nil)
	if not ok1 then
		logging.error(
			`Failed to load luau bytecode for '{linkPath}'. Make sure it uses roblox paths and not string requires.`
		)
		process.exit(1)
		return nil
	end

	const pathResolver = newPathResolver(linkPath)
	const ok2, result = pcall(resolveFunction, pathResolver)
	if ok2 and path.parse(result) then
		return result
	end

	return nil
end

const function _rewriteLink(p: string, useStringRequires: boolean?)
	const contents = fs.readFileToString(p)

	if string.find(contents, "-- fixed types", 1, true) then
		logging.info(`Skipped (already fixed): {path.format(p)}`)
		return
	end

	const linkTargetPath = _resolveLinkTargetPath(p)
	if not linkTargetPath then
		return
	end

	const initFolder, mainLuauPath = _getMainLuauPath(linkTargetPath)
	if not mainLuauPath then
		logging.warn(`No main luau file found for link target '{linkTargetPath}' of '{p}'`)
		return
	end

	const types = _collectTypes(mainLuauPath)
	local requireExpression = string.match(contents, "require%b()")
	if not requireExpression then
		return
	end

	if useStringRequires then
		const fixedPath = if initFolder then path.relative(p, initFolder) else path.relative(p, mainLuauPath)
		requireExpression = `require("{fixedPath}")`
	end

	const newContentsBuilder = {
		"-- fixed types",
		`const {LINK_NAME} = {requireExpression}`,
	}

	local length = 2
	for _, item in ipairs(types) do
		length += 1
		newContentsBuilder[length] = `export type {item.decl} = {LINK_NAME}.{item.ref}`
	end
	newContentsBuilder[length + 1] = `return {LINK_NAME}`

	do
		const ok, err = pcall(function()
			fs.remove(p)
		end)
		if not ok then
			logging.error(`Failed to delete hardlink at {p}: {err}`)
		else
			logging.success(`Removed hardlink {path.format(p)}`)
		end
	end

	do
		const ok, err = pcall(function()
			fs.writeStringToFile(p, table.concat(newContentsBuilder, "\n"))
		end)
		if not ok then
			logging.error(`Failed to write to {p}: {err}`)
		else
			logging.success(`Fixed {path.format(p)}`)
		end
	end
end

const function fixWallyTypes(packages: string, useStringRequires: boolean?)
	if not (packages and fs.exists(packages :: string) and fs.type(packages) == "dir") then
		logging.error(`There is no directories at {packages}.`)
		process.exit(1)
		return -- process.exit doesn't count as return
	end

	for _, entry in ipairs(fs.listDirectory(packages)) do
		const p = path.format(path.join(packages, entry.name))
		const ext = path.extname(p)
		if ext ~= "" and VALID_EXTENSIONS[ext:sub(2)] and fs.type(p) == "file" then
			_rewriteLink(p, useStringRequires)
		end
	end
end

return fixWallyTypes
