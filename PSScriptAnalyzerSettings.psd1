# Used by tests\Invoke-AllTests.ps1. Every rule is on except these:
@{
    ExcludeRules = @(
        # The engines talk to a person in a console window: Write-Host is what they are for
        'PSAvoidUsingWriteHost'
        # Questions, undo and restore points are handled by the tools themselves, not by -WhatIf and -Confirm
        'PSUseShouldProcessForStateChangingFunctions'
        # Short internal helpers such as Thk, Brush and Check read better without parameter names
        'PSAvoidUsingPositionalParameters'
        # Internal functions that return a list are named after the list
        'PSUseSingularNouns'
        # Used where a missing device, service or setting is an expected answer
        'PSAvoidUsingEmptyCatchBlock'
        # Event handlers must accept the sender even when they do not use it
        'PSReviewUnusedParameter'
    )
}
