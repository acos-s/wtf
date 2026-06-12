const PARENT_PATH_VALUE = utf8.char(128331, 9832)

const path = require("@std/path")

type PathResolver = typeof(setmetatable(
	{} :: {
		FindFirstChild: (self: PathResolver, childName: string, recursive: boolean?) -> PathResolver,
		WaitForChild: (self: PathResolver, childName: string) -> PathResolver,
		[string]: PathResolver,
	},
	{} :: { __call: (self: PathResolver) -> string }
))

const PathResolverMetatable = {}
function PathResolverMetatable:__call()
	local components = table.clone(self.__components)
	local root = table.remove(components, 1) :: string
	if not root then
		error("Cannot get root of empty path?")
	end

	local parsedPath = path.parse(root)
	for _, component in components do
		if component == PARENT_PATH_VALUE then
			const parentPath = path.dirname(parsedPath)
			if not parentPath then
				error(`Couldn't get parent of {path}?`)
			end

			parsedPath = parentPath
		else
			parsedPath = path.join(parsedPath, component)
		end
	end

	return parsedPath
end
function PathResolverMetatable:__index(path: string): any
	if path == "Parent" then
		table.insert(self.__components, PARENT_PATH_VALUE)
	elseif path == "WaitForChild" then
		return function(_, childName: string)
			table.insert(self.__components, childName)
			return self
		end
	elseif path == "FindFirstChild" then
		return function(_, childName: string, recursive: boolean)
			if recursive then
				error("recursive not supported yet!")
			end

			table.insert(self.__components, childName)
			return self
		end
	else
		table.insert(self.__components, path :: string)
	end

	return self
end

const function newPathResolver(base: string): PathResolver
	local pathResolver = setmetatable({ __components = { base } }, PathResolverMetatable) :: never
	return pathResolver
end

return newPathResolver
