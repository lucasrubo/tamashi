# Testa o "pedido de atenção" (FlashWindowEx), igual ao Discord quando chega
# mensagem: abre uma janelinha, espera você focar outra e faz ela piscar na
# barra. O Tamashi ignora a janela que já está em primeiro plano.
#
#   powershell -ExecutionPolicy Bypass -File scripts\flash-test.ps1 [-Delay 5]

param([int]$Delay = 5)

Add-Type -AssemblyName System.Windows.Forms
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class Flash {
    [StructLayout(LayoutKind.Sequential)]
    public struct FLASHWINFO { public uint cbSize; public IntPtr hwnd; public uint dwFlags; public uint uCount; public uint dwTimeout; }
    [DllImport("user32.dll")] public static extern bool FlashWindowEx(ref FLASHWINFO fi);
    // FLASHW_ALL | FLASHW_TIMERNOFG: pisca até a janela ganhar o foco.
    public static void Start(IntPtr hwnd) {
        var fi = new FLASHWINFO { hwnd = hwnd, dwFlags = 3 | 12, uCount = uint.MaxValue };
        fi.cbSize = (uint)Marshal.SizeOf(fi);
        FlashWindowEx(ref fi);
    }
}
'@

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Teste de atenção'
$form.Size = New-Object System.Drawing.Size(360, 140)
$label = New-Object System.Windows.Forms.Label
$label.Dock = 'Fill'
$label.TextAlign = 'MiddleCenter'
$label.Text = "Foque outra janela: pisco em $Delay s.`nFeche para encerrar."
$form.Controls.Add($label)

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = $Delay * 1000
$timer.Add_Tick({
    $timer.Stop()
    [Flash]::Start($form.Handle)
    $label.Text = "Pedi atenção.`nClique em 'Pedir de novo' ou feche."
    $again.Visible = $true
})

$again = New-Object System.Windows.Forms.Button
$again.Text = 'Pedir de novo'
$again.Dock = 'Bottom'
$again.Visible = $false
$again.Add_Click({ $label.Text = "Foque outra janela: pisco em $Delay s."; $timer.Start() })
$form.Controls.Add($again)

$form.Add_Shown({ $timer.Start() })
[System.Windows.Forms.Application]::Run($form)
