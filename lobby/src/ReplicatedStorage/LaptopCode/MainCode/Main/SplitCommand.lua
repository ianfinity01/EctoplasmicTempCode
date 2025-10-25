--!strict
export type singleCmd = {
	sections: {string},
	stdOutFile: string?,
	stdErrFile: string?,
	outConcat: boolean,
	errConcat: boolean,
	redirect: boolean,
	readFrom: string?
}

function split(command: string): ({{string | {string}}} | string, boolean?)
	local result = {} :: {{string | {string}}}
	local sections = {} :: {string | {string}}
	local currentSection = ""
	local quoteMode = ""
	local escape = false
	local bgRun = false
	local skip = 0
	for i = 1, command:len() do
		if skip > 0 then
			skip -= 1
			continue
		end
		
		local char = command:sub(i, i)
		local escapeUsed = false
		local addChar = false
		local startEscape = false
		if quoteMode == "" and (char == " " or char == "\n" or char == "|" or char == ">" or char == "<") then
			if (char == "|" or char == " " or char == ">" or char == "<") and escape then
				escapeUsed = true
				addChar = true
			else
				local errMode = false
				if currentSection ~= "" then
					if char == ">" and (currentSection == "1" or currentSection == "2") then
						if currentSection == "2" then
							errMode = true
						end
					else
						table.insert(sections, currentSection)
					end
					currentSection = ""
				end
				
				if char == "|" then
					if #sections > 0 then
						table.insert(result, sections)
						sections = {}
					end
				elseif char == ">" then
					local inserted
					if errMode then
						inserted = {"2>"}
					else
						inserted = {">"}
					end
					
					table.insert(sections, inserted)
					
					local nextChar = command:sub(i + 1, i + 1)
					if nextChar == ">" then
						inserted[1] ..= ">"
						skip = 1
					elseif errMode and nextChar == "&" then
						local one = command:sub(i + 2, i + 2)
						if one == "1" then
							local endChar = command:sub(i + 3, i + 3)
							if endChar == "" or endChar == " " or endChar == "\n" or endChar == "|" then
								inserted[1] ..= "&1"
								skip = 2
							end
						end
					end
				elseif char == "<" then
					local inserted = {"<"}
					table.insert(sections, inserted)
					
					local nextChar = command:sub(i + 1, i + 1)
					if nextChar == "<" then
						inserted[1] ..= "<"
						skip = 1
						
						return "<< operator not yet supported by EctOS."
					end
				end
			end
		elseif char == "\\" then
			if escape then
				escapeUsed = true
				addChar = true
			else
				startEscape = true
			end
		elseif (char == "\"" or char == "'") and quoteMode == ""  then
			if escape then
				escapeUsed = true
				addChar = true
			else
				quoteMode = char
			end
		elseif char == "&" and quoteMode == "" and i == command:len() then
			if escape then
				escapeUsed = true
				addChar = true
			else
				bgRun = true
			end
		elseif (char == quoteMode) then
			if escape then
				escapeUsed = true
				addChar = true
			else
				quoteMode = ""
			end
		else
			addChar = true
		end
		
		if quoteMode ~= "" and escape and not escapeUsed then
			currentSection ..= "\\"
		end
		if addChar then
			currentSection ..= char
		end
		escape = false
		if startEscape then
			escape = true
		end
	end
	if currentSection ~= "" then
		table.insert(sections, currentSection)
	end
	if #sections > 0 then
		table.insert(result, sections)
	end

	if quoteMode ~= "" then
		return "No close quotation"
	end
	
	return result, bgRun
end

return function(cmd: string): ({singleCmd} | string, boolean?)
	local result, bgRun = split(cmd)
	
	if typeof(result) == "string" then
		return result
	end
	
	local cmds = {}
	for _, sc in result do
		local singleCmd = sc :: {string | {string}}
		
		local cmd = {
			sections = {},
			stdOutFile = nil,
			stdErrFile = nil,
			outConcat = false,
			errConcat = false,
			redirect = false,
			readFrom = nil
		} :: singleCmd
		
		local sectionInd = 0
		while sectionInd < #singleCmd do
			sectionInd += 1
			local val = singleCmd[sectionInd]
			
			if typeof(val) == "table" then
				local action = val[1]
				if not action then warn("empty action in command") end
				
				if action == ">" or action == ">>" then
					local target = singleCmd[sectionInd + 1]
					if not target or typeof(target) == "table" then
						cmd.stdOutFile = nil
						continue
					end
					
					cmd.stdOutFile = target
					cmd.outConcat = action == ">>"
					sectionInd += 1
				elseif action == "2>" or action == "2>>" then
					local target = singleCmd[sectionInd + 1]
					if not target or typeof(target) == "table" then
						cmd.stdErrFile = nil
						continue
					end

					cmd.stdErrFile = target
					cmd.errConcat = action == "2>>"
					sectionInd += 1
				elseif action == "2>&1" then
					if #singleCmd ~= sectionInd then
						continue -- fsr linux only recognizes this operator if its last?
					end 
					
					cmd.redirect = true
				elseif action == "<" then
					local target = singleCmd[sectionInd + 1]
					if not target or typeof(target) == "table" then
						cmd.readFrom = nil
						continue
					end

					cmd.readFrom = target
					sectionInd += 1
				else
					warn("unrecognized action: "..action)
				end
			else
				table.insert(cmd.sections, val)
			end
		end
		
		if #cmd.sections == 0 then
			continue
		end
		
		table.insert(cmds, cmd)
	end
	
	return cmds, bgRun
end