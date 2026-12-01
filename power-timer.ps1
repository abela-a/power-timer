# Power Timer - small GUI for Windows sleep and hibernate timeouts.
# Reads and writes the active power plan through powercfg. 0 minutes = never.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Settings = @(
    @{ Label = 'Sleep after';                        Alias = 'STANDBYIDLE';    Change = 'standby-timeout' },
    @{ Label = 'Hibernate after (time spent asleep)'; Alias = 'HIBERNATEIDLE'; Change = 'hibernate-timeout' }
)

# powercfg output is localized, so take the last two hex values (AC, then DC)
# instead of matching English labels.
function Get-TimeoutMinutes([string]$alias) {
    $out = powercfg /q SCHEME_CURRENT SUB_SLEEP $alias 2>$null | Out-String
    $hex = [regex]::Matches($out, '0x[0-9a-fA-F]{8}') | ForEach-Object { $_.Value }
    if ($hex.Count -lt 2) { return $null }
    $vals = $hex[-2], $hex[-1] | ForEach-Object {
        $sec = [Convert]::ToInt64($_, 16)
        if ($sec -ge 0x7fffffff) { 0 } else { [int][math]::Round($sec / 60) }
    }
    return @{ AC = $vals[0]; DC = $vals[1] }
}

function Get-PlanName {
    $line = powercfg /getactivescheme 2>$null | Out-String
    if ($line -match '\((.+)\)') { return $Matches[1] }
    return 'unknown'
}

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Power Timer'
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.ClientSize = New-Object System.Drawing.Size(460, 230)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

$plan = New-Object System.Windows.Forms.Label
$plan.Location = New-Object System.Drawing.Point(16, 14)
$plan.AutoSize = $true
$form.Controls.Add($plan)

foreach ($h in @(@{ T = 'Plugged in'; X = 250 }, @{ T = 'On battery'; X = 350 })) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $h.T
    $l.Location = New-Object System.Drawing.Point($h.X, 44)
    $l.AutoSize = $true
    $l.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
    $form.Controls.Add($l)
}

$inputs = @{}
$y = 72
foreach ($s in $Settings) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $s.Label
    $l.Location = New-Object System.Drawing.Point(16, ($y + 3))
    $l.AutoSize = $true
    $form.Controls.Add($l)

    foreach ($side in @(@{ K = 'AC'; X = 250 }, @{ K = 'DC'; X = 350 })) {
        $n = New-Object System.Windows.Forms.NumericUpDown
        $n.Location = New-Object System.Drawing.Point($side.X, $y)
        $n.Width = 80
        $n.Minimum = 0
        $n.Maximum = 9999
        $form.Controls.Add($n)
        $inputs["$($s.Alias)-$($side.K)"] = $n
    }
    $y += 36
}

$hint = New-Object System.Windows.Forms.Label
$hint.Text = 'Minutes. 0 = never.'
$hint.ForeColor = [System.Drawing.Color]::DimGray
$hint.Location = New-Object System.Drawing.Point(16, $y)
$hint.AutoSize = $true
$form.Controls.Add($hint)

$status = New-Object System.Windows.Forms.Label
$status.Location = New-Object System.Drawing.Point(16, 196)
$status.Size = New-Object System.Drawing.Size(180, 20)
$status.ForeColor = [System.Drawing.Color]::SeaGreen
$form.Controls.Add($status)

function Load-Values {
    $plan.Text = "Active power plan: $(Get-PlanName)"
    foreach ($s in $Settings) {
        $v = Get-TimeoutMinutes $s.Alias
        if ($v) {
            $inputs["$($s.Alias)-AC"].Value = [math]::Min($v.AC, 9999)
            $inputs["$($s.Alias)-DC"].Value = [math]::Min($v.DC, 9999)
        }
    }
}

function New-Button($text, $x, $width) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.Location = New-Object System.Drawing.Point($x, 190)
    $b.Size = New-Object System.Drawing.Size($width, 28)
    $form.Controls.Add($b)
    return $b
}

$apply   = New-Button 'Apply'    370 74
$refresh = New-Button 'Refresh'  290 74
$adv     = New-Button 'Advanced' 210 74

$apply.Add_Click({
    foreach ($s in $Settings) {
        powercfg /change "$($s.Change)-ac" ([int]$inputs["$($s.Alias)-AC"].Value) | Out-Null
        powercfg /change "$($s.Change)-dc" ([int]$inputs["$($s.Alias)-DC"].Value) | Out-Null
    }
    Load-Values
    $status.ForeColor = [System.Drawing.Color]::SeaGreen
    $status.Text = "Saved $(Get-Date -Format 'HH:mm:ss')"
})
$refresh.Add_Click({ Load-Values; $status.Text = '' })
$adv.Add_Click({ Start-Process control.exe 'powercfg.cpl,,3' })

$form.AcceptButton = $apply
Load-Values
[void]$form.ShowDialog()
