.PHONY: functions-selfcheck

functions-selfcheck:
	cd functions && npm ci && npm run selfcheck
