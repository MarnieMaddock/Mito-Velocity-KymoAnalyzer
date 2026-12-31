# Mito-Velocity-KymoAnalyzer

[![DOI](https://zenodo.org/badge/github/1272937366.svg)](https://doi.org/10.5281/zenodo.25820615)

This workflow is adapted from the [KymoAanalyzer FIJI macros](https://github.com/encaladawebsite/KymoAnalyzer/tree/main/KymoAnalyzer_v1.01) developed by Neumann et al. for quantitative analysis of mitochondrial trafficking in neurons. This workflow was developed for Fiji/ImageJ and uses the KymographBuilder plugin to generate kymographs.

Neumann S, Chassefeyre R, Campbell GE, Encalada SE. KymoAnalyzer: a software tool for the quantitative analysis of intracellular transport in neurons. Traffic. 2017 Jan;18(1):71-88. doi: 10.1111/tra.12456. Epub 2016 Dec 11. PMID: 27770501; PMCID: PMC5473519.

![Workflow overview](images/workflow.svg)
Figure: Kymograph based workflow for quantification of mitochondrial trafficking along neurites using a modified KymoAnalyzer analysis pipeline. Mitochondrial trafficking was analysed using FIJI macros adapted from KymoAnalyzer (Neumann et al., 2017), available at: https://github.com/MarnieMaddock/Mito-Velocity-KymoAnalyzer. A) Neurite Preprocessing. 1) Mitochondrial time-lapse images are used as input and (2) maximum-intensity projections are generated to facilitate neurite identification. 3) Continuous neurites are manually traced using the polyline tool and 4) straightened along their longitudinal axis to generate straightened mitochondrial time series. B) Kymograph generation and track annotation. (1-2) Straightened time series are smoothed to reduce image noise and 3) converted to kymographs, in which distance along the neurite is represented on the x-axis and time on the y-axis. 4) Individual mitochondrial trajectories are manually traced and saved as regions of interest (ROIs) for downstream analysis within the macros. C) Automated track classification and quantification. 1A) Mitochondrial trajectories are classified as stationary when displacement from the track centre is ≤ 0.35 µm or as moving when displacement > 0.35 µm. As neurite polarity could not be reliably assigned, anterograde and retrograde trajectories are combined as moving mitochondria. 1B) Individual trajectories are segmented into continuous movement, pause and directional reversal events for event-level analysis. 2) Quantified trafficking metrics include cargo population, moving mitochondria, percentage of time spent moving, net velocity, segmental velocity, combined run length, pause duration, pause frequency and directional switch frequency. Pause and switch frequencies are also normalised to trajectory duration and expressed per second.

### Image requirements

Input images should be:

- `.tif` files
- single-channel
- single z-slice
- time-lapse stacks with multiple frames
- spatially calibrated with pixel size metadata
- temporally calibrated with frame interval metadata

Velocity calculations require both pixel size and frame interval metadata.

## Workflow

Run the macros in this order:

1. `01_Neurite_Straightening.ijm`
2. `02_Kymograph_Generation_and_Track_Annotation.ijm`
3. `03_Cargo_Population.ijm`
4. `04_Net_Velocity.ijm`
5. `05_Segmental_Velocity.ijm`

## Step 1. Neurite straightening

Run:

```text
01_Neurite_Straightening.ijm
```

### User steps

1. Select the folder containing the original time-lapse TIFF images.
2. Adjust brightness and contrast if required.
3. Trace neurites on the maximum-intensity projection using the polyline tool.
4. Press `T` after tracing each neurite to add it to the ROI Manager.
5. Click `OK` when all neurites have been added.
6. Enter the straightening width for each neurite when prompted.

---

## Step 2. Kymograph generation and track annotation

Run:

```text
02_Kymograph_Generation_and_Track_Annotation.ijm
```

### User steps

1. Select the `Neurite_Tracks/` folder.
2. Inspect each generated kymograph.
3. Trace mitochondrial tracks using the polyline tool.
4. Click `OK` after each track.
5. Continue until all tracks have been annotated.
6. Optionally remove incorrectly drawn tracks.

### Outputs

```text
Neurite_Tracks/
└── Kymograph/
    ├── *_kymograph.tif
    ├── Track_ROIs/
    └── Track_check_info/
```

## Step 3. Cargo population analysis

Run:

```text
03_Cargo_Population.ijm
```

### User steps

1. Run the macro.
2. When prompted, select the `Neurite_Tracks/` folder generated in Step 1.
3. The macro will automatically locate:
   - kymographs in `Kymograph/`
   - mitochondrial track ROIs in `Kymograph/Track_ROIs/`
4. No further user interaction is required.

---

## Step 4. Net velocity analysis

Run:

```text
04_Net_Velocity.ijm
```

### User steps

1. Run the macro.
2. When prompted, select the same `Neurite_Tracks/` folder used in Step 3.
3. The macro will automatically:
   - load classified ROIs from `CP_ROIs/`
   - load the corresponding kymographs
   - extract image calibration from the original straightened neurite stack
4. No further user interaction is required.

---

## Step 5. Segmental velocity and pause analysis

Run:

```text
05_Segmental_Velocity.ijm
```

### User steps

1. Run the macro.
2. When prompted, select the same `Neurite_Tracks/` folder used in the previous analyses.
3. The macro will automatically:
   - load classified ROIs from `CP_ROIs/`
   - load the corresponding kymographs
   - calculate movement segments, pauses and run lengths
4. No further user interaction is required.

## Core KymoAnalyzer functionality retained

The downstream trafficking analysis implemented in KymoAnalyzer was retained, including:

- mitochondrial track annotation on kymographs
- cargo population classification
- net velocity calculations
- segmental velocity calculations
- run length measurements
- pause duration and pause frequency calculations
- flux and density calculations

This allows results generated by this workflow to remain conceptually comparable to those produced using the original KymoAnalyzer pipeline.

### 1. Neurite straightening before kymograph generation

**Original KymoAnalyzer workflow**

Users draw a polyline directly on the original movie and generate a kymograph from that line.

**Modified workflow**

Users first trace neurites on a maximum-intensity projection. Each neurite is then automatically straightened and saved as an individual time-series image prior to kymograph generation.

**Rationale**

- simplifies neurite selection in complex neuronal networks
- allows multiple neurites to be analysed from a single movie
- standardises neurite orientation before kymograph generation
- creates reusable straightened neurite images for quality control and re-analysis

---

### 2. Automated extraction of imaging metadata

**Original KymoAnalyzer workflow**

Pixel size and frame rate are entered manually by the user.

**Modified workflow**

Pixel size and frame interval are extracted directly from image metadata whenever available.

**Rationale**

- reduces manual data entry
- minimises user error

---

### 3. Simplified folder structure

**Original KymoAnalyzer workflow**

Each movie is stored in a separate analysis folder containing multiple subdirectories.

**Modified workflow**

All outputs are organised within a single `Neurite_Tracks` directory structure.

**Rationale**

- simplifies batch processing
- reduces file-management complexity

---

### Summary

The principal analytical calculations are derived from KymoAnalyzer. The modifications primarily affect image preprocessing, workflow automation, metadata handling, quality control and file organisation, while retaining the core trafficking metrics and classification logic.

## Citation

Zenodo: https://doi.org/10.5281/zenodo.25820615
