# Pamiec procesow Atola i serwera modelu (MB)
Get-Process Atol, llama-server -ErrorAction SilentlyContinue | Group-Object Name | ForEach-Object { "$($_.Name): $($_.Count) szt., $([math]::Round(($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB)) MB" }
