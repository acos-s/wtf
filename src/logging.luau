const colorful = require("@batteries/colorful")

const logging = { silent = false }

const function safePrint<T...>(...: T...)
	if logging.silent then
		return
	end
	print(...)
end

function logging.success(message: string)
	safePrint(colorful.color.green(message))
end

function logging.error(message: string)
	safePrint(colorful.color.red(message))
end

function logging.warn(message: string)
	safePrint(colorful.color.yellow(message))
end

function logging.info(message: string)
	safePrint(colorful.color.blue(message))
end

return logging
