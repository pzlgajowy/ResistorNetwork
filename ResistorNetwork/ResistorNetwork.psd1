@{
    RootModule        = 'ResistorNetwork.psm1'
    ModuleVersion     = '1.1.0'
    GUID              = 'd6f1c9a1-bb7f-458b-b75a-3a1b29d76fd8'
    Author            = 'Pawel L.'
    Copyright         = '(c) 2026 pzl_gajowy. All rights reserved.'
    Description       = 'Selecting a configuration of 1–3 resistors (series / parallel / mixed) to achieve a specified equivalent resistance.'
    PowerShellVersion = '5.1'
    FunctionsToExport = @('Find-ResistorNetwork', 'Get-ParallelResistance', 'ConvertTo-Ohm')
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
	PrivateData = @{
        PSData = @{
            Tags       = @('resistor', 'electronics', 'E-series')
            ProjectUri = 'https://github.com/pzlgajowy/ResistorNetwork' 
        }
    }
}
