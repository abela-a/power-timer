# Power Timer - small GUI for the Windows lid close action and the
# sleep / hibernate timeouts. Reads and writes the active power plan
# through powercfg. Timeouts are in minutes, 0 = never.

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$Timeouts = @(
    @{ Label = 'Sleep after';                         Alias = 'STANDBYIDLE' },
    @{ Label = 'Hibernate after (time spent asleep)'; Alias = 'HIBERNATEIDLE' }
)
$LidActions = @('Do nothing', 'Sleep', 'Hibernate', 'Shut down')   # index = powercfg value

# The preset this app was built around: closing the lid keeps the laptop
# running, it sleeps after 3 idle minutes and hibernates 10 minutes later.
$PresetValues = @{ Lid = 0; STANDBYIDLE = 3; HIBERNATEIDLE = 10 }

# Registry ids used to look up the Windows default values.
$SettingIds = @{
    LIDACTION     = @{ Sub = '4f971e89-eebd-4455-a8de-9e59040e7347'; Id = '5ca83367-6e45-459f-a27b-476b1d01c936'; Fallback = 1 }
    STANDBYIDLE   = @{ Sub = '238c9fa8-0aad-41ed-83f4-97be242c8f20'; Id = '29f6c1db-86da-48c5-9fdb-f2b67b1f44da'; Fallback = 0 }
    HIBERNATEIDLE = @{ Sub = '238c9fa8-0aad-41ed-83f4-97be242c8f20'; Id = '9d7815a6-7ee4-497e-8888-515a05f02364'; Fallback = 0 }
}
$BalancedGuid = '381b4222-f694-41f0-9685-ff5bb260df2e'

# /qh also lists hidden settings (the lid action is hidden on some laptops).
# Output is localized, so take the last two hex values (AC, then DC)
# instead of matching English labels.
function Get-PowerValues([string]$sub, [string]$alias) {
    $out = powercfg /qh SCHEME_CURRENT $sub $alias 2>$null | Out-String
    $hex = [regex]::Matches($out, '0x[0-9a-fA-F]{8}') | ForEach-Object { $_.Value }
    if ($hex.Count -lt 2) { return $null }
    return @{ AC = [Convert]::ToInt64($hex[-2], 16); DC = [Convert]::ToInt64($hex[-1], 16) }
}

function Set-PowerValues([string]$sub, [string]$alias, [long]$ac, [long]$dc) {
    powercfg /setacvalueindex SCHEME_CURRENT $sub $alias $ac | Out-Null
    powercfg /setdcvalueindex SCHEME_CURRENT $sub $alias $dc | Out-Null
}

function ConvertTo-Minutes([long]$sec) {
    if ($sec -ge 0x7fffffff) { return 0 }   # "never" on some plans
    return [int][math]::Min([math]::Round($sec / 60), 9999)
}

function Get-PlanGuid {
    $line = powercfg /getactivescheme 2>$null | Out-String
    if ($line -match '[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}') { return $Matches[0].ToLower() }
    return $BalancedGuid
}

# Windows keeps the factory values that `powercfg -restoredefaultschemes`
# uses in the registry: first the OEM/user defaults, then the built-in
# defaults for each plan. A plan you created yourself has neither, so it
# falls back to the Balanced plan's defaults.
function Get-DefaultValues([string]$alias) {
    $ids = $SettingIds[$alias]
    $root = 'HKLM:\SYSTEM\CurrentControlSet\Control\Power'
    foreach ($scheme in (Get-PlanGuid), $BalancedGuid) {
        foreach ($path in "$root\User\Default\PowerSchemes\$scheme\$($ids.Sub)\$($ids.Id)",
                          "$root\PowerSettings\$($ids.Sub)\$($ids.Id)\DefaultPowerSchemeValues\$scheme") {
            $v = Get-ItemProperty $path -ErrorAction SilentlyContinue
            if ($v -and $null -ne $v.ACSettingIndex -and $null -ne $v.DCSettingIndex) {
                return @{ AC = [long]$v.ACSettingIndex; DC = [long]$v.DCSettingIndex }
            }
        }
    }
    return @{ AC = $ids.Fallback; DC = $ids.Fallback }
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
$form.ClientSize = New-Object System.Drawing.Size(480, 262)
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

function Add-RowLabel($text, $y) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text
    $l.Location = New-Object System.Drawing.Point(16, ($y + 3))
    $l.AutoSize = $true
    $form.Controls.Add($l)
}

$inputs = @{}
$y = 72

Add-RowLabel 'When I close the lid' $y
foreach ($side in @(@{ K = 'AC'; X = 250 }, @{ K = 'DC'; X = 350 })) {
    $c = New-Object System.Windows.Forms.ComboBox
    $c.DropDownStyle = 'DropDownList'
    $c.Location = New-Object System.Drawing.Point($side.X, $y)
    $c.Width = 92
    [void]$c.Items.AddRange($LidActions)
    $form.Controls.Add($c)
    $inputs["LID-$($side.K)"] = $c
}
$y += 36

foreach ($t in $Timeouts) {
    Add-RowLabel $t.Label $y
    foreach ($side in @(@{ K = 'AC'; X = 250 }, @{ K = 'DC'; X = 350 })) {
        $n = New-Object System.Windows.Forms.NumericUpDown
        $n.Location = New-Object System.Drawing.Point($side.X, $y)
        $n.Width = 92
        $n.Minimum = 0
        $n.Maximum = 9999
        $form.Controls.Add($n)
        $inputs["$($t.Alias)-$($side.K)"] = $n
    }
    $y += 36
}

$hint = New-Object System.Windows.Forms.Label
$hint.Text = 'Timeouts in minutes. 0 = never.'
$hint.ForeColor = [System.Drawing.Color]::DimGray
$hint.Location = New-Object System.Drawing.Point(16, $y)
$hint.AutoSize = $true
$form.Controls.Add($hint)

$status = New-Object System.Windows.Forms.Label
$status.Location = New-Object System.Drawing.Point(250, $y)
$status.Size = New-Object System.Drawing.Size(214, 20)
$status.TextAlign = 'TopRight'
$status.ForeColor = [System.Drawing.Color]::SeaGreen
$form.Controls.Add($status)

function Load-Values {
    $plan.Text = "Active power plan: $(Get-PlanName)"
    $lid = Get-PowerValues SUB_BUTTONS LIDACTION
    if ($lid) {
        $inputs['LID-AC'].SelectedIndex = [int]$lid.AC
        $inputs['LID-DC'].SelectedIndex = [int]$lid.DC
    }
    foreach ($t in $Timeouts) {
        $v = Get-PowerValues SUB_SLEEP $t.Alias
        if ($v) {
            $inputs["$($t.Alias)-AC"].Value = ConvertTo-Minutes $v.AC
            $inputs["$($t.Alias)-DC"].Value = ConvertTo-Minutes $v.DC
        }
    }
}

function New-Button($text, $x, $width) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.Location = New-Object System.Drawing.Point($x, 226)
    $b.Size = New-Object System.Drawing.Size($width, 28)
    $form.Controls.Add($b)
    return $b
}

$preset  = New-Button 'Preset'          16  76
$default = New-Button 'Windows default' 96  116
$adv     = New-Button 'Advanced'        216 80
$refresh = New-Button 'Refresh'         300 76
$apply   = New-Button 'Apply'           380 84

$tip = New-Object System.Windows.Forms.ToolTip
$tip.SetToolTip($preset, 'Lid close: do nothing, sleep after 3 min, hibernate 10 min later. Click Apply to save.')
$tip.SetToolTip($default, 'Fill in the Windows default values for the active plan. Click Apply to save.')

function Set-Pending {
    $status.ForeColor = [System.Drawing.Color]::DarkOrange
    $status.Text = 'Not saved yet - click Apply'
}

$preset.Add_Click({
    foreach ($k in 'AC', 'DC') {
        $inputs["LID-$k"].SelectedIndex = $PresetValues.Lid
        foreach ($t in $Timeouts) { $inputs["$($t.Alias)-$k"].Value = $PresetValues[$t.Alias] }
    }
    Set-Pending
})

$default.Add_Click({
    $lid = Get-DefaultValues LIDACTION
    $inputs['LID-AC'].SelectedIndex = [int]$lid.AC
    $inputs['LID-DC'].SelectedIndex = [int]$lid.DC
    foreach ($t in $Timeouts) {
        $v = Get-DefaultValues $t.Alias
        $inputs["$($t.Alias)-AC"].Value = ConvertTo-Minutes $v.AC
        $inputs["$($t.Alias)-DC"].Value = ConvertTo-Minutes $v.DC
    }
    Set-Pending
})

$apply.Add_Click({
    Set-PowerValues SUB_BUTTONS LIDACTION $inputs['LID-AC'].SelectedIndex $inputs['LID-DC'].SelectedIndex
    foreach ($t in $Timeouts) {
        Set-PowerValues SUB_SLEEP $t.Alias ([long]$inputs["$($t.Alias)-AC"].Value * 60) ([long]$inputs["$($t.Alias)-DC"].Value * 60)
    }
    powercfg /setactive SCHEME_CURRENT | Out-Null
    Load-Values
    $status.ForeColor = [System.Drawing.Color]::SeaGreen
    $status.Text = "Saved $(Get-Date -Format 'HH:mm')"
})
$refresh.Add_Click({ Load-Values; $status.Text = '' })
$adv.Add_Click({ Start-Process control.exe 'powercfg.cpl,,3' })

$form.AcceptButton = $apply
Load-Values
[void]$form.ShowDialog()
