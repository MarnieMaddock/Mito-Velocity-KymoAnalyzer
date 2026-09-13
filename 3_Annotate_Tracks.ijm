// Adapted from the KymoAnalyzer CargoPopulation.ijm macro.
//
// Core KymoAnalyzer calculations were retained, including:
// - interpolation of track coordinates;
// - classification of tracks as anterograde, retrograde, reversing or stationary;
// - calculation of cargo population, density, flux, switch frequency and reversal points.
//
// Main modifications in this version:
// - adapted input/output paths for a flat Neurite_Tracks folder structure;
// - matched kymographs to Track_ROIs using the pipeline filename convention;
// - extracted pixel size and frame interval from the original straightened
//   neurite stack metadata instead of requiring manual entry;
// - added checks for missing frame interval metadata.

// Clear log window and reset ROI Manager
print("\\Clear");
roiManager("Reset");

// Select Neurite_Tracks folder
input = getDirectory("Choose Neurite_Tracks folder");

// Input folders
OriginalInput = input;
KymoInput = input + "Kymograph" + File.separator;
RoiInput  = input + "Kymograph" + File.separator + "Track_ROIs" + File.separator;

// Output folders
outputCP_ROI   = input + "CP_ROIs" + File.separator;
outputX_coor   = input + "X_coor" + File.separator;
outputY_coor   = input + "Y_coor" + File.separator;
outputCPNum    = input + "CargoPopulation" + File.separator;
outputSF       = input + "SF" + File.separator;
outputSFperSec = input + "SFperSec" + File.separator;
outputRevPoint = input + "RevPoint" + File.separator;
outputInfo     = input + "Info" + File.separator;
outputFlux     = input + "Flux" + File.separator;
outputDensity  = input + "Density" + File.separator;

// Create output folders
File.makeDirectory(outputCP_ROI);
File.makeDirectory(outputX_coor);
File.makeDirectory(outputY_coor);
File.makeDirectory(outputCPNum);
File.makeDirectory(outputSF);
File.makeDirectory(outputSFperSec);
File.makeDirectory(outputRevPoint);
File.makeDirectory(outputInfo);
File.makeDirectory(outputFlux);
File.makeDirectory(outputDensity);

// Get kymograph files
Kymolist = getFileList(KymoInput);
Kymolist = Array.sort(Kymolist);

// Process each kymograph
for (fileIndex = 0; fileIndex < Kymolist.length; fileIndex++) {

    if (endsWith(Kymolist[fileIndex], ".tif") || endsWith(Kymolist[fileIndex], ".tiff")) {

        kymoFile = Kymolist[fileIndex];

		// Parse either naming convention
		if (indexOf(kymoFile, " (Projected Kymograph)") != -1) {
		
		    // Old KymoAnalyzer naming
		    suffixStart = indexOf(kymoFile, " (Projected Kymograph)");
		    base = substring(kymoFile, 0, suffixStart);
		
		} else if (endsWith(kymoFile, "_kymograph.tif")) {
		
		    // New pipeline naming
		    base = replace(kymoFile, "_kymograph.tif", "");
		
		} else if (endsWith(kymoFile, "_kymograph.tiff")) {
		
		    // New pipeline naming (.tiff)
		    base = replace(kymoFile, "_kymograph.tiff", "");
		
		} else {
		
		    print("Could not parse kymograph filename:");
		    print(kymoFile);
		    continue;
		}
		
		// Restore original ROI filename pattern
		base = replace(base, "_Neurite", ".tif_Neurite");
		
		roiFile = base + "_tracks.zip";

        if (File.exists(RoiInput + roiFile)) {

            print("Processing: " + kymoFile);
            CargoPopulationFlat(kymoFile, roiFile);

        } else {

            print("Missing ROI file for:");
            print(kymoFile);
            print("Expected:");
            print(RoiInput + roiFile);
        }
    }
}

run("Close All");
exit("Done");

//-------------FUNCTION TO CALCULATE THE CARGO POPULATION-----------------

function CargoPopulationFlat(file1, file2) {

    roiManager("Reset");

	// Work out original straightened stack filename from ROI filename
	originalFile = replace(file2, "_tracks.zip", ".tif");
	
	// Open original straightened neurite stack
	open(OriginalInput + originalFile);
	
	// Read pixel calibration
	getPixelSize(unit, pixelWidth, pixelHeight, voxelDepth);
	PxlSize = pixelWidth;
	
	// Read frame interval (sec/frame)
	frameIntervalSec = Stack.getFrameInterval();
	
	if (frameIntervalSec <= 0) {
	
	    close();
	
	    exit("Frame interval metadata missing in:\n" + originalFile);
	}
	
	// Convert sec/frame → frames/sec
	Frame = 1 / frameIntervalSec;
	
	print("========== Original calibration ==========");
	print("Original file: " + originalFile);
	print("Pixel size: " + PxlSize + " " + unit + "/pixel");
	print("Frame interval: " + frameIntervalSec + " sec/frame");
	print("Frame rate: " + Frame + " frames/sec");
	print("==========================================");
	
	// Close original movie
	close();
	
	// Open kymograph
	open(KymoInput + file1);

    // Open ROIs: clicked tracks
    roiManager("Open", RoiInput + file2);
    setOption("Show All", true);
    roiCount = roiManager("count");

    // Get XY coordinates for each track
    for (n = 0; n < roiCount; n++) {

        roiManager("Select", n);
        name = Roi.getName;
        setBatchMode(true);

        getSelectionCoordinates(xTemp, yTemp);

        j = yTemp.length;
        x = newArray();
        y = newArray();

        if (yTemp[0] > yTemp[yTemp.length - 1]) {
            for (ii = 0; ii < yTemp.length; ii++) {
                j = j - 1;
                x = Array.concat(x, xTemp[j]);
                y = Array.concat(y, yTemp[j]);
            }
        } else {
            for (ii = 0; ii < yTemp.length; ii++) {
                x = Array.concat(x, xTemp[ii]);
                y = Array.concat(y, yTemp[ii]);
            }
        }

        length2 = ((y[y.length - 1] - y[0]) + 1) / Frame;

        // Calculate interpolated coordinates with decimal points
        xcoor = newArray();
        ycoor = newArray();

        for (ii = 0; ii < x.length - 1; ii++) {

            if (x[ii + 1] == x[ii]) {
                Y = y[ii] - 0.1;

                for (jj = y[ii] * 10; jj < y[ii + 1] * 10; jj++) {
                    Y = Y + 0.1;
                    xcoor = Array.concat(xcoor, x[ii]);
                    ycoor = Array.concat(ycoor, Y);
                }

            } else {
                m = (y[ii + 1] - y[ii]) / (x[ii + 1] - x[ii]);
                b = y[ii] - (m * x[ii]);
                Y = y[ii] - 0.1;

                for (jj = y[ii] * 10; jj < y[ii + 1] * 10; jj++) {
                    Y = Y + 0.1;
                    X = (Y - b) / m;
                    xcoor = Array.concat(xcoor, X);
                    ycoor = Array.concat(ycoor, Y);
                }
            }
        }

        xcoor = Array.concat(xcoor, x[x.length - 1]);
        ycoor = Array.concat(ycoor, y[y.length - 1]);

        // Save XY coordinates
        fxcoor = File.open(outputX_coor + "X_Coor_" + name + "_" + baseName(file1) + ".txt");
        for (ii = 0; ii < xcoor.length; ii++) {
            print(fxcoor, xcoor[ii]);
        }
        File.close(fxcoor);

        fycoor = File.open(outputY_coor + "Y_Coor_" + name + "_" + baseName(file1) + ".txt");
        for (ii = 0; ii < ycoor.length; ii++) {
            print(fycoor, ycoor[ii]);
        }
        File.close(fycoor);

        // Calculate track centre
        sumX = xcoor[0];
        for (ii = 1; ii < xcoor.length; ii++) {
            sumX = sumX + xcoor[ii];
        }

        trackCenter = sumX / xcoor.length;

        // Stationary/mobile threshold
        cmin = 0.35;
        dXtrackCenter = newArray();
        SF = 0;
        SFperSec = 0;

        for (ii = 0; ii < xcoor.length - 1; ii++) {

            dXtrackCenter = Array.concat(dXtrackCenter, PxlSize * abs(xcoor[ii] - trackCenter));

            if (dXtrackCenter[ii] > cmin) {

                roiManager("Rename", "mobile_" + name);

                // Reversal threshold
                cminRV = 0.35;
                index = newArray();
                RevPointX = newArray();
                RevPointY = newArray();

                limit = 0;

                for (kk = 1; kk < xcoor.length - 1; kk++) {

                    done = false;
                    prev = kk - 1;
                    next = kk + 1;

                    dXprev = PxlSize * (parseFloat(xcoor[kk]) - parseFloat(xcoor[prev]));
                    dXnext = PxlSize * (parseFloat(xcoor[kk]) - parseFloat(xcoor[next]));

                    if (prev == 0) done = true;
                    if (next == xcoor.length - 1) done = true;
                    if (prev == limit) done = true;

                    while (abs(dXprev) <= cminRV && abs(dXnext) <= cminRV && !done) {
                        prev--;
                        next++;
                        dXprev = PxlSize * (parseFloat(xcoor[kk]) - parseFloat(xcoor[prev]));
                        dXnext = PxlSize * (parseFloat(xcoor[kk]) - parseFloat(xcoor[next]));

                        if (next == xcoor.length - 1) done = true;
                        if (prev == 0) done = true;
                        if (prev == limit) done = true;
                    }

                    if (abs(dXprev) >= cminRV && abs(dXnext) >= cminRV) {

                        if ((dXprev < 0 && dXnext < 0) || (dXprev > 0 && dXnext > 0)) {

                            index = Array.concat(index, kk);
                            index = Array.concat(index, next);

                            roiManager("Rename", "reversal_" + name);
                            roiManager("Set Color", "yellow");
                            roiManager("Set Line Width", 2);

                            RevPointX = Array.concat(RevPointX, xcoor[kk]);
                            RevPointY = Array.concat(RevPointY, ycoor[kk]);

                            limit = kk;
                        }
                    }
                }

				if (RevPointX.length > 0) {
				
				    rpX = File.open(outputRevPoint + "RevPointX_" + name + "_" + baseName(file1) + ".txt");
				
				    for (jj = 0; jj < RevPointX.length; jj++) {
				        print(rpX, RevPointX[jj]);
				    }
				
				    File.close(rpX);
				
				    rpY = File.open(outputRevPoint + "RevPointY_" + name + "_" + baseName(file1) + ".txt");
				
				    for (jj = 0; jj < RevPointY.length; jj++) {
				        print(rpY, RevPointY[jj]);
				    }
				
				    File.close(rpY);
				}

                SF = index.length / 2;
                SFperSec = SF / length2;

                sf = File.open(outputSF + "SF_" + name + "_" + baseName(file1) + ".txt");
                print(sf, SF);
                File.close(sf);

                sfps = File.open(outputSFperSec + "SFperSec_" + name + "_" + baseName(file1) + ".txt");
                print(sfps, SFperSec);
                File.close(sfps);
            }

            if (startsWith(Roi.getName, "mobile")) {

                dXmobile = parseFloat(xcoor[xcoor.length - 1]) - parseFloat(xcoor[0]);

                if (dXmobile > 0) {
                    roiManager("Rename", "anterograde_" + name);
                    roiManager("Set Color", "green");
                    roiManager("Set Line Width", 2);
                }

                if (dXmobile < 0) {
                    roiManager("Rename", "retrograde_" + name);
                    roiManager("Set Color", "red");
                    roiManager("Set Line Width", 2);
                }

                if (dXmobile == 0) {
                    roiManager("Rename", "stationary_" + name);
                    roiManager("Set Color", "blue");
                    roiManager("Set Line Width", 2);
                }

                sf = File.open(outputSF + "SF_" + name + "_" + baseName(file1) + ".txt");
                print(sf, SF);
                File.close(sf);

                sfps = File.open(outputSFperSec + "SFperSec_" + name + "_" + baseName(file1) + ".txt");
                print(sfps, SFperSec);
                File.close(sfps);
            }
        }
    }

    setBatchMode(false);

    // Count final populations
    anterograde = newArray();
    retrograde = newArray();
    reversal = newArray();
    stationary = newArray();

    for (n = 0; n < roiCount; n++) {

        roiManager("Select", n);

        if (startsWith(Roi.getName, "anterograde")) {
            anterograde = Array.concat(anterograde, n);
        }

        if (startsWith(Roi.getName, "retrograde")) {
            retrograde = Array.concat(retrograde, n);
        }

        if (startsWith(Roi.getName, "reversal")) {
            reversal = Array.concat(reversal, n);
        }

        if (startsWith(Roi.getName, "track")) {
            name = Roi.getName;
            stationary = Array.concat(stationary, n);
            roiManager("Rename", "stationary_" + name);
            roiManager("Set Color", "blue");
            roiManager("Set Line Width", 2);
        }

        if (startsWith(Roi.getName, "stationary")) {
            stationary = Array.concat(stationary, n);
        }
    }

    Ante = anterograde.length;
    Retro = retrograde.length;
    Reverse = reversal.length;
    Stationary = stationary.length;

    tracksNum = Ante + Retro + Reverse + Stationary;

    if (tracksNum == 0) {
        print("No tracks found for " + file1);
        close();
        return;
    }

    AntePCT = Ante / tracksNum;
    RetroPCT = Retro / tracksNum;
    ReversePCT = Reverse / tracksNum;
    StationaryPCT = Stationary / tracksNum;

    w = PxlSize * getWidth();
    h = getHeight() / Frame;

    AnteDensity = Ante / w;
    RetroDensity = Retro / w;
    ReverseDensity = Reverse / w;
    StationaryDensity = Stationary / w;

    AnteFlux = Ante / (w * h);
    RetroFlux = Retro / (w * h);
    ReverseFlux = Reverse / (w * h);

    outBase = baseName(file1);

    CPNum = File.open(outputCPNum + "CP_Num_" + outBase + ".txt");
    print(CPNum, Ante);
    print(CPNum, Retro);
    print(CPNum, Reverse);
    print(CPNum, Stationary);
    File.close(CPNum);

    CPPCT = File.open(outputCPNum + "CP_PCT_" + outBase + ".txt");
    print(CPPCT, AntePCT);
    print(CPPCT, RetroPCT);
    print(CPPCT, ReversePCT);
    print(CPPCT, StationaryPCT);
    File.close(CPPCT);

    density = File.open(outputDensity + "Density_" + outBase + ".txt");
    print(density, AnteDensity);
    print(density, RetroDensity);
    print(density, ReverseDensity);
    print(density, StationaryDensity);
    File.close(density);

    flux = File.open(outputFlux + "Flux_" + outBase + ".txt");
    print(flux, AnteFlux);
    print(flux, RetroFlux);
    print(flux, ReverseFlux);
    File.close(flux);

    count = roiManager("count");
    array = newArray(count);

    for (ii = 0; ii < count; ii++) {
        array[ii] = ii;
    }

    roiManager("Select", array);
    roiManager("Save", outputCP_ROI + "CP_" + outBase + ".zip");
    roiManager("Reset");

    close();
}

function baseName(fileName) {
    temp = replace(fileName, ".tiff", "");
    temp = replace(temp, ".tif", "");
    return temp;
}
exit("Done");