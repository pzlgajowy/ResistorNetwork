#Requires -Version 5.1
<#
    ResistorNetwork Module
    Selecting a configuration of 1-3 resistors (series / parallel / mixed) 
	to achieve a specified equivalent resistance. 
	Exports: Find-ResistorNetwork, Get-ParallelResistance, ConvertTo-Ohm.
#>
Write-Host -ForegroundColor Cyan "    ResistorNetwork Module"
Write-Host "Selecting a configuration of 1-3 resistors (series / parallel / mixed) to achieve a specified equivalent resistance."
Write-Host -NoNewline "Exports: "
Write-Host -NoNewline -ForegroundColor Cyan "Find-ResistorNetwork"
Write-Host -NoNewline ", "
Write-Host -NoNewline -ForegroundColor Cyan "Get-ParallelResistance"
Write-Host -NoNewline ", "
Write-Host -NoNewline -ForegroundColor Cyan "ConvertTo-Ohm"
Write-Host "."


$script:inv = [System.Globalization.CultureInfo]::InvariantCulture

# --- Fast search implemented in C# (compiled once on module import) -----
if (-not ('RNetSearch' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Globalization;

public class RSol
{
    public int Count;
    public string Topology;
    public string Formula;
    public double Req;
    public double DevPct;
}

public static class RNetSearch
{
    static string F(double v)
    {
        CultureInfo c = CultureInfo.InvariantCulture;
        if (v >= 1e6) return (v / 1e6).ToString("0.######", c) + "M";
        if (v >= 1e3) return (v / 1e3).ToString("0.######", c) + "k";
        return v.ToString("0.######", c);
    }

    public static List<RSol> Find(double[] v, double target, double tolPct, int maxN)
    {
        List<RSol> res = new List<RSol>();
        int n = v.Length;
        double tol = tolPct / 100.0;

        Action<int, string, string, double> add = delegate(int cnt, string topo, string formula, double req)
        {
            double e = (req - target) / target;
            if (Math.Abs(e) <= tol)
            {
                RSol s = new RSol();
                s.Count = cnt; s.Topology = topo; s.Formula = formula;
                s.Req = req; s.DevPct = e * 100.0;
                res.Add(s);
            }
        };

        // 1 resistor
        for (int i = 0; i < n; i++)
            add(1, "R1", F(v[i]), v[i]);

        if (maxN >= 2)
        {
            for (int i = 0; i < n; i++)
                for (int j = i; j < n; j++)
                {
                    double a = v[i], b = v[j];
                    add(2, "R1 + R2", F(a) + " + " + F(b), a + b);
                    add(2, "R1 || R2", F(a) + " || " + F(b), a * b / (a + b));
                }
        }

        if (maxN >= 3)
        {
            // purely series / purely parallel: combinations with repetitions
            for (int i = 0; i < n; i++)
                for (int j = i; j < n; j++)
                    for (int k = j; k < n; k++)
                    {
                        double a = v[i], b = v[j], c = v[k];
                        add(3, "R1 + R2 + R3", F(a) + " + " + F(b) + " + " + F(c), a + b + c);
                        add(3, "R1 || R2 || R3", F(a) + " || " + F(b) + " || " + F(c),
                            1.0 / (1.0 / a + 1.0 / b + 1.0 / c));
                    }

            // (R1 + R2) || R3  and  R1 + (R2 || R3): non-equivalent expressions
            for (int i = 0; i < n; i++)
                for (int j = i; j < n; j++)
                {
                    double p = v[i], q = v[j];
                    double ser = p + q;
                    double par = p * q / (p + q);
                    for (int k = 0; k < n; k++)
                    {
                        double c = v[k];
                        add(3, "(R1 + R2) || R3",
                            "(" + F(p) + " + " + F(q) + ") || " + F(c),
                            ser * c / (ser + c));
                        add(3, "R1 + (R2 || R3)",
                            F(c) + " + (" + F(p) + " || " + F(q) + ")",
                            c + par);
                    }
                }
        }

        res.Sort(delegate(RSol x, RSol y)
        {
            int d = x.Count.CompareTo(y.Count);
            if (d != 0) return d;
            return Math.Abs(x.DevPct).CompareTo(Math.Abs(y.DevPct));
        });
        return res;
    }
}
'@
}

# =================== private functions ===================

# --- Base values of the series (1.0 ... 9.x) ---------------------------------
function Get-SeriesBase {
    param([string]$Name)
    switch ($Name) {
        'E6'  { return @(1.0, 1.5, 2.2, 3.3, 4.7, 6.8) }
        'E12' { return @(1.0, 1.2, 1.5, 1.8, 2.2, 2.7, 3.3, 3.9, 4.7, 5.6, 6.8, 8.2) }
        'E24' { return @(1.0, 1.1, 1.2, 1.3, 1.5, 1.6, 1.8, 2.0, 2.2, 2.4, 2.7, 3.0,
                         3.3, 3.6, 3.9, 4.3, 4.7, 5.1, 5.6, 6.2, 6.8, 7.5, 8.2, 9.1) }
        'E96' { return @(
            1.00, 1.02, 1.05, 1.07, 1.10, 1.13, 1.15, 1.18, 1.21, 1.24, 1.27, 1.30,
            1.33, 1.37, 1.40, 1.43, 1.47, 1.50, 1.54, 1.58, 1.62, 1.65, 1.69, 1.74,
            1.78, 1.82, 1.87, 1.91, 1.96, 2.00, 2.05, 2.10, 2.15, 2.21, 2.26, 2.32,
            2.37, 2.43, 2.49, 2.55, 2.61, 2.67, 2.74, 2.80, 2.87, 2.94, 3.01, 3.09,
            3.16, 3.24, 3.32, 3.40, 3.48, 3.57, 3.65, 3.74, 3.83, 3.92, 4.02, 4.12,
            4.22, 4.32, 4.42, 4.53, 4.64, 4.75, 4.87, 4.99, 5.11, 5.23, 5.36, 5.49,
            5.62, 5.76, 5.90, 6.04, 6.19, 6.34, 6.49, 6.65, 6.81, 6.98, 7.15, 7.32,
            7.50, 7.68, 7.87, 8.06, 8.25, 8.45, 8.66, 8.87, 9.09, 9.31, 9.53, 9.76) }
        'E192' { return @(
            1.00, 1.01, 1.02, 1.04, 1.05, 1.06, 1.07, 1.09, 1.10, 1.11, 1.13, 1.14,
            1.15, 1.17, 1.18, 1.20, 1.21, 1.23, 1.24, 1.26, 1.27, 1.29, 1.30, 1.32,
            1.33, 1.35, 1.37, 1.38, 1.40, 1.42, 1.43, 1.45, 1.47, 1.49, 1.50, 1.52,
            1.54, 1.56, 1.58, 1.60, 1.62, 1.64, 1.65, 1.67, 1.69, 1.72, 1.74, 1.76,
            1.78, 1.80, 1.82, 1.84, 1.87, 1.89, 1.91, 1.93, 1.96, 1.98, 2.00, 2.03,
            2.05, 2.08, 2.10, 2.13, 2.15, 2.18, 2.21, 2.23, 2.26, 2.29, 2.32, 2.34,
            2.37, 2.40, 2.43, 2.46, 2.49, 2.52, 2.55, 2.58, 2.61, 2.64, 2.67, 2.71,
            2.74, 2.77, 2.80, 2.84, 2.87, 2.91, 2.94, 2.98, 3.01, 3.05, 3.09, 3.12,
            3.16, 3.20, 3.24, 3.28, 3.32, 3.36, 3.40, 3.44, 3.48, 3.52, 3.57, 3.61,
            3.65, 3.70, 3.74, 3.79, 3.83, 3.88, 3.92, 3.97, 4.02, 4.07, 4.12, 4.17,
            4.22, 4.27, 4.32, 4.37, 4.42, 4.48, 4.53, 4.59, 4.64, 4.70, 4.75, 4.81,
            4.87, 4.93, 4.99, 5.05, 5.11, 5.17, 5.23, 5.30, 5.36, 5.42, 5.49, 5.56,
            5.62, 5.69, 5.76, 5.83, 5.90, 5.97, 6.04, 6.12, 6.19, 6.26, 6.34, 6.42,
            6.49, 6.57, 6.65, 6.73, 6.81, 6.90, 6.98, 7.06, 7.15, 7.23, 7.32, 7.41,
            7.50, 7.59, 7.68, 7.77, 7.87, 7.96, 8.06, 8.16, 8.25, 8.35, 8.45, 8.56,
            8.66, 8.76, 8.87, 8.98, 9.09, 9.20, 9.31, 9.42, 9.53, 9.65, 9.76, 9.88) }
        default {
            # E48: 10^(i/48) rounded to 3 significant figures (in accordance with the standard)
            $n = [int]$Name.Substring(1)
            $list = for ($i = 0; $i -lt $n; $i++) {
                [math]::Round([math]::Pow(10, $i / $n), 2)
            }
            return @($list)
        }
    }
}

# =================== public functions ==================

# --- Parsing notations such as 4.7k, 4k7, 2M2, 330R, 100 -----------------------
<#
.SYNOPSIS
    Converts resistance values (4.7k, 4k7, 2M2, 330R, 100) to ohms.
.EXAMPLE
    ConvertTo-Ohm 4k7     # 4700
#>
function ConvertTo-Ohm {
    [CmdletBinding()]
    [OutputType([double])]
    param([Parameter(Mandatory = $true, Position = 0, ValueFromPipeline = $true)][string]$Text)
    $t = $Text.Trim().Replace(',', '.').Replace(' ', '')
    $t = $t -replace '(?i)(ohm|Ω)$', ''
    # Note: Hashtables keys in PowerShell are case-insensitive, so 'k' = 'K' and 'm' = 'M' (mega, not milli).
    $mult = @{ 'R' = 1.0; 'k' = 1e3; 'M' = 1e6; 'G' = 1e9 }
    if ($t -match '^(\d+)([RkKMG])(\d+)$') {
        # notation using a letter in place of the decimal point, e.g., 4k7
        return [double]::Parse("$($Matches[1]).$($Matches[3])", $inv) * $mult[$Matches[2]]
    }
    if ($t -match '^([\d.]+)([RkKMG]?)$') {
        $m = 1.0
        if ($Matches[2]) { $m = $mult[$Matches[2]] }
        return [double]::Parse($Matches[1], $inv) * $m
    }
    throw "The value '$Text' could not be parsed."
}

<#
.SYNOPSIS
    Selects a configuration of 1, 2, or 3 resistors with a specified equivalent resistance.

.DESCRIPTION
    It searches through all combinations (including repetitions) of values 
	from the -Values array or from the selected series (E6, E12, E24, E48, E96, E192) and evaluates the following topologies:
      1 resistor : R1
      2 resistors: R1 + R2,  R1 || R2
      3 resistors: R1 + R2 + R3,  R1 || R2 || R3,
                   (R1 + R2) || R3,  R1 + (R2 || R3)
	Returns networks whose equivalent resistance falls within the tolerance.
	Results are sorted first by number of resistors, then by deviation.

.PARAMETER Target
    Target equivalent resistance [ohm]. The following notations are also accepted: 4.7k, 2M2, 330R.

.PARAMETER Tolerance
    Permissible relative deviation, expressed as a percentage (default 1).

.PARAMETER Values
    Custom resistor value list [ohm]. If provided, -Series is ignored.

.PARAMETER Series
    Series: E6, E12, E24, E48, E96, E192 (default E48).

.PARAMETER MinValue
    Lower bound of the values generated from the series [ohm] (default 10 ... 1M).

.PARAMETER MaxValue
    Upper bound of the values generated from the series [ohm] (default 10 ... 1M).

.PARAMETER MaxResistors
    Maximum number of resistors in the network: 1, 2, or 3 (default 3).

.PARAMETER Top
    Number of best results to display (default 20).

.EXAMPLE
    Find-ResistorNetwork -Target 1234 -Tolerance 0.5 -Series E24

.EXAMPLE
    Find-ResistorNetwork -Series E48 -Tolerance 0.1 -MaxResistors 2 -MinValue 18 -MaxValue 10k -Target 12

.EXAMPLE
    PS >$Custom_Values = -split '1k1 2k3 3k4 4k8 5k7 6k9 8k3 11k'
    PS >$Custom_Values = @("1k1", "2k3", "3k4", "4k8", "5k7", "6k9", "8k3", "11k")
    PS >Find-ResistorNetwork -Values $Custom_Values -Target 6k8 | ft

.EXAMPLE
    PS >Find-ResistorNetwork -Values 1k1, 2k3, 3k4, 4k8, 5k7, 6k9, 8k3, 11k -Target 6k8 | ft

#>
function Find-ResistorNetwork {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true, Position = 0)]
        [string]$Target,

        [double]$Tolerance = 1.0,

        [string[]]$Values,

        [ValidateSet('E6', 'E12', 'E24', 'E48', 'E96', 'E192')]
        [string]$Series = 'E24',

        [string]$MinValue = '10',
        [string]$MaxValue = '1M',

        [ValidateRange(1, 3)]
        [int]$MaxResistors = 3,

        [int]$Top = 20
    )

    $ErrorActionPreference = 'Stop'
    $targetOhm = ConvertTo-Ohm $Target
    if ($targetOhm -le 0) { throw 'The target resistance must be positive.' }

    # --- Preparing the list of values -----------------------------------------
    if ($Values -and $Values.Count -gt 0) {
        $vals = $Values | ForEach-Object { ConvertTo-Ohm $_ }
        $source = 'custom list'
    }
    else {
        $lo = ConvertTo-Ohm $MinValue
        $hi = ConvertTo-Ohm $MaxValue
        $base = Get-SeriesBase $Series
        $e0 = [int][math]::Floor([math]::Log10($lo))
        $e1 = [int][math]::Ceiling([math]::Log10($hi))
        $vals = foreach ($e in $e0..$e1) {
            foreach ($b in $base) {
                $v = [math]::Round($b * [math]::Pow(10, $e), 9)
                if ($v -ge $lo * 0.999999 -and $v -le $hi * 1.000001) { $v }
            }
        }
        $source = "series $Series, $MinValue ... $MaxValue"
    }
    $vals = @($vals | Where-Object { $_ -gt 0 } | Sort-Object -Unique)
    if ($vals.Count -eq 0) { throw 'No resistor values to search for.' }

    Write-Host ("Target: {0} ohm, tolerance: {1}%, number of values: {2} ({3}), max resistors: {4}" -f `
            $targetOhm, $Tolerance, $vals.Count, $source, $MaxResistors)

    $found = [RNetSearch]::Find([double[]]$vals, $targetOhm, $Tolerance, $MaxResistors)

    if ($found.Count -eq 0) {
        Write-Warning 'No network was found within the specified tolerance. Increase -Tolerance, -MaxResistors or the range of values.'
        return
    }

    Write-Host ("Networks found: {0} (showing {1})" -f $found.Count, [math]::Min($Top, $found.Count))

    $found | Select-Object -First $Top | ForEach-Object {
        [pscustomobject]@{
            Resistors        = $_.Count
            Topology         = $_.Topology
            Formula          = $_.Formula
            'Req[ohm]'       = [math]::Round($_.Req, 4)
            'Deviation[%]'   = [math]::Round($_.DevPct, 4)
        }
    }

}

<#
.SYNOPSIS
    Calculates the equivalent resistance of any number of resistors connected in parallel.

.DESCRIPTION
    Accepts values as numbers or in the notations supported by ConvertTo-Ohm
    (4.7k, 4k7, 2M2, 330R, 47M, 100 ...). Values can be given as separate
    arguments, as an array, or through the pipeline.
    Calculation: Req = 1 / (1/R1 + 1/R2 + ... + 1/Rn).
    If any resistor is 0 ohm (short circuit), the result is 0.
    Returns the equivalent resistance in ohms ([double]).

.PARAMETER Value
    Resistor values (number or text such as 1k5, 47M).

.EXAMPLE
    Get-ParallelResistance 1k 1k          # 500

.EXAMPLE
    Get-ParallelResistance 1k5 47M 330R 2M2

.EXAMPLE
    Get-ParallelResistance -Value 100, 220, 470

.EXAMPLE
    '1k', '2k2', '4k7' | Get-ParallelResistance
#>
function Get-ParallelResistance {
    [CmdletBinding()]
    [OutputType([double])]
    param(
        [Parameter(Mandatory = $true, Position = 0, ValueFromPipeline = $true, ValueFromRemainingArguments = $true)]
        [Alias('Values')]
        [string[]]$Value
    )

    begin {
        $sumG  = 0.0     # sum of conductances [S]
        $count = 0
        $short = $false
    }
    process {
        foreach ($item in $Value) {
            $r = ConvertTo-Ohm $item
            if ($r -lt 0) { throw "Resistance cannot be negative: '$item'." }
            if ($r -eq 0) { $short = $true }
            else          { $sumG += 1.0 / $r }
            $count++
        }
    }
    end {
        if ($count -eq 0) { throw 'No resistor values were provided.' }
        if ($short)       { return 0.0 }
        return (1.0 / $sumG)
    }
}

Export-ModuleMember -Function Find-ResistorNetwork, Get-ParallelResistance, ConvertTo-Ohm
