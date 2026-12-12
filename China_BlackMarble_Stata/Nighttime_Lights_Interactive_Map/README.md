# Explore nighttime lights, 1992–2025

## Install JupyterLab with Anaconda

Skip this step if JupyterLab is already installed and the notebook runs.
Otherwise, install [Anaconda Distribution](https://www.anaconda.com/download)
and open **Anaconda Prompt** from the Windows Start menu. Run:

```bat
conda create -n nighttime-lights --override-channels -c conda-forge python=3.12 jupyterlab pandas openpyxl "plotly>=5.20"
conda activate nighttime-lights
```

The first command installs JupyterLab and the notebook's dependencies. Run it
only once. The second command selects that environment for your current session.
See the [Jupyter installation guide](https://jupyter.org/install).

Adapted from the [EconMacro Plotly and Jupyter tutorial](https://www.jamelsaadaoui.com/drawing-an-interactive-map-for-the-geopolitical-risks-with-jupyter/).
The notebook uses pandas to prepare the released country-year data and
Plotly Express to create the maps. No internet connection is needed to
generate the dashboard once the Python packages are installed.

## Run on Windows

1. **Extract All**. In File Explorer, open the extracted folder containing
   `README.md`, `code` and `data`. The workbook and display files are included.
2. Copy the full folder path from Explorer (Ctrl+L, then Ctrl+C). In PowerShell,
   change into that folder. Replace the example path with the one you copied:

   ```powershell
   Set-Location "C:\path\to\Nighttime_Lights_Interactive_Map_V2"
   Test-Path .\code\Nighttime_Lights_Interactive_Map.ipynb
   ```

   Continue only if the test prints **True**. If it prints **False**, check the
   folder path before launching JupyterLab.
3. Install the packages if they are not already installed, then start JupyterLab
   on a separate port, with the project folder as its root:

   ```powershell
   py -m pip install jupyterlab pandas openpyxl "plotly>=5.20"
   py -m jupyterlab --no-browser --port=8895 --ServerApp.root_dir="$($PWD.Path)"
   ```

   Keep PowerShell open. Copy the full local HTTP URL it prints into Chrome.
   Use that URL, including its token and actual port. Do not reuse the old
   `localhost:8888` tab or open a temporary `jpserver-…-open.html` file.
   Keep the token private. The correct JupyterLab file browser shows `code`
   and `data` on the left.
4. Open `code/Nighttime_Lights_Interactive_Map.ipynb` and choose
   **Run → Run All Cells**. Open `outputs/nighttime_lights_interactive.html`
   in Chrome after the final cell completes. If Chrome blocks the local HTML
   file, open another PowerShell window in the project folder and run:

   ```powershell
   py -m http.server 8000 --bind 127.0.0.1 --directory outputs
   ```

   Open `http://127.0.0.1:8000/nighttime_lights_interactive.html`.
   Press **Ctrl+C** in that PowerShell window when finished.

## What's in the dashboard

The two maps start in 2025. Move the year slider and hover for a value.
The corrected totals use the same fixed bins as the EconMacro post.
The top-coding adjustment is undefined where the cleaned total is zero.
The country-history selector includes all 228 countries and territories.
The map draws 174 polygons from Natural Earth and 53 illustrative location
dots; the remaining entity is available in country history.

The [released workbook](https://www.jamelsaadaoui.com/measuring-nighttime-lights-country-year-panel-1992-2025/)
combines Chiovelli et al.'s 1992–2023 totals with EconMacro's 2024–2025
extension. See its **Boundary check** sheet before comparing 2023 and 2024.
[Natural Earth](https://www.naturalearthdata.com/downloads/110m-cultural-vectors/110m-admin-0-countries/)
provides public-domain display polygons. Territory dots are approximate
representative locations; neither layer is used to calculate the totals.

For GitHub, commit the source files and omit `outputs/` and
`.ipynb_checkpoints/`. To share the interactive result, share the generated
HTML separately or host it on GitHub Pages; GitHub's notebook preview does
not execute Plotly JavaScript.
