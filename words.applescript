-- Prints the words and buttons that Gatekeeper and the Installer show.
set found to ""
tell application "System Events"
	repeat with appName in {"CoreServicesUIAgent", "Installer"}
		if exists process appName then
			repeat with w in windows of process appName
				repeat with e in entire contents of w
					try
						if role of e is "AXStaticText" then set found to found & appName & ": " & (value of e as text) & linefeed
						if role of e is "AXButton" then set found to found & appName & " button: " & (name of e as text) & linefeed
					end try
				end repeat
			end repeat
		end if
	end repeat
end tell
return found
