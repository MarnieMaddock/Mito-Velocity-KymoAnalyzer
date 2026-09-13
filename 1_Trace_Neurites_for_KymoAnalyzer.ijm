// Mito trafficking semi-automated kymograph workflow
// Assumes: 1 channel, 1 z-slice, time-lapse stack

// This macro is a custom preprocessing step developed to prepare images for
// downstream KymoAnalyzer-style mitochondrial trafficking analysis.
//
// It does not generate kymographs or quantify tracks. Instead, it allows the
// user to trace neurites on a maximum-intensity projection, straightens each
// traced neurite from the original time-lapse stack, and exports straightened
// neurite time-series images for later kymograph generation and track analysis.


// Ask user to select the folder containing the original time-lapse images
dir1 = getDirectory("Choose Source Directory of original images");
// Define output folders
resultsDir = dir1+"Neurite_Tracks/";
roiDir = dir1+"ROIs/";
montageDir = dir1+"Montage_Results/";
// Create output folders if they do not already exist
File.makeDirectory(resultsDir);
File.makeDirectory(montageDir);
File.makeDirectory(roiDir);

// Process all TIFF files in the selected folder
processFolder(dir1);

function processFolder(dir1) {
    list = getFileList(dir1);
    // Sort files alphabetically for consistent processing order
    list = Array.sort(list);
    for (i = 0; i < list.length; i++) {
        if (endsWith(list[i], ".tif")) {
            processFile(dir1, list[i]);
        }
    }
} 

function processFile(dir1, file){
	// Open the current image
	open(dir1 + File.separator + file);
	print(dir1 + File.separator + file);
	
	// Store the image title for later window selection
    StackName = getTitle();
    selectWindow(StackName);
	// Clear ROI Manager at the start of each image
	if (isOpen("ROI Manager")) {
	    roiManager("Deselect");
	    roiManager("Delete");
	}
	
	// Get image dimensions and calibration metadata
	getDimensions(width, height, channels, slices, frames);
    getVoxelSize(pixelWidth, pixelHeight, voxelDepth, unit);
    frameInterval = Stack.getFrameInterval();
	
	// Print image metadata to the Log window
    print("\\Clear");
    print("Image: " + StackName);
    print("Width: " + width);
    print("Height: " + height);
    print("Frames: " + frames);
    print("Pixel width: " + pixelWidth + " " + unit + "/pixel");
    print("Frame interval: " + frameInterval + " sec");

	 // Stop the macro if the image does not match the required format
    if (channels != 1 || slices != 1 || frames < 2) {
        exit("This macro expects 1 channel, 1 z-slice, and multiple time frames.");
    }
    
	// If frame interval is missing, ask the user to manually enter it
    if (frameInterval == 0) {
        Dialog.create("Frame interval missing");
        Dialog.addNumber("Frame interval (sec/frame):", 5);
        Dialog.show();
        frameInterval = Dialog.getNumber();
    }

    // Convert display copy
	// Select original stack and standardise image bit depth
    selectWindow(StackName);
    Imagebit = bitDepth();
     // Convert RGB images to indexed 8-bit colour before converting to 16-bit
    if (Imagebit == 24) run("8-bit Color", "number=256");
    // Convert image to 16-bit
    run("16-bit");
	// Allow user to manually adjust brightness/contrast for visualisation
    waitForUser("Adjust brightness/contrast if needed, then click OK.");

    // Invert LUT only, values unchanged
    // Force grayscale first
	run("Grays");
    getLut(reds, greens, blues);
    // Invert LUT colours without changing pixel intensity values
    for (i=0; i<reds.length; i++) {
        reds[i] = 255-reds[i];
        greens[i] = 255-greens[i];
        blues[i] = 255-blues[i];
    }
    // Apply inverted LUT
    setLut(reds, greens, blues);

    // ----------------------------
    // Make max projection for tracing
    // ----------------------------
    selectWindow(StackName);
    // Generate a maximum-intensity projection across time frames
    run("Z Project...", "projection=[Max Intensity]");
    rename("Max_Proj");
 	// Enhance contrast of projection for easier neurite tracing
    run("Enhance Contrast", "saturated=0.35");
	
	 // Clear any existing ROIs before neurite tracing
    if (roiManager("count") > 0) {
        roiManager("Delete");
    }
	// Set polyline tool for manual neurite tracing
    setTool("polyline");
    // Set default line width for neurite tracing
    run("Line Width...", "line=9");
	// Ask user to trace neurites and add each trace to ROI Manager
    waitForUser("Trace each neurite path on Max_Proj. Add each traced neurite to ROI Manager by pressing T. Click OK when finished.");
	
	// Count how many neurite ROIs were added
    neuriteCount = roiManager("count");

	// Stop the macro if no neurites were traced
    if (neuriteCount == 0) {
        exit("No neurite ROIs were added to the ROI Manager.");
    }
	// Display all neurite ROIs with labels
    roiManager("Show All with labels");

	// Save max projection with neurite overlays
    selectWindow("Max_Proj");
    saveAs("Tiff", roiDir + StackName + "_MaxProj_neurite_ROIs.tif");
    roiManager("Save", roiDir + StackName + "_neurite_ROIs.zip");
	rename("Max_Proj");
	 // Set default straightening width in pixels
	defaultLineWidth = 9;
	// Save all neurite ROIs first
	roiManager("Save", roiDir + StackName + "_neurite_ROIs.zip");

	defaultLineWidth = 9;
	
	 // Loop through each traced neurite ROI
	for (n = 0; n < neuriteCount; n++) {
		// Ask user to specify the line width for straightening this neurite
	    Dialog.create("Neurite " + (n + 1) + " settings");
	    Dialog.addNumber("Line width for this neurite (pixels):", defaultLineWidth);
	    Dialog.show();
	    lineWidth = Dialog.getNumber();
	
	    // Start from clean original image
		// Select ROI on the image it was drawn on
		selectWindow("Max_Proj");
		roiManager("Select", n);
		
		// Stop if the selected neurite ROI is not active
		if (selectionType() == -1) {
		    exit("ROI Manager could not select neurite " + (n + 1) + " on Max_Proj.");
		}
		
		// Copy that ROI selection onto the original time stack
		selectWindow(StackName);
		Stack.setFrame(1);
		run("Restore Selection");
		run("Line Width...", "line=" + lineWidth);
		
		// Stop if the ROI did not transfer correctly to the original stack
		if (selectionType() == -1) {
		    exit("No ROI transferred to original stack for neurite " + (n + 1));
		}
	
	    // Duplicate original stack with this ROI active
	    dupName = "source_neurite_" + (n + 1);
	    run("Duplicate...", "title=" + dupName + " duplicate");
	
	    // Re-apply the same ROI to duplicate
	    selectWindow(dupName);
	    roiManager("Select", n);
	    run("Line Width...", "line=" + lineWidth);
		
		outName = StackName + "_Neurite_" + (n + 1) + "_straightened_time_stack";

		// Straighten the neurite across all time frames
		run("Straighten...", "line=" + lineWidth + " process");
		
		// The straightened stack becomes the active image.
		// Rename it explicitly because newer Fiji versions ignore title= here.
		rename(outName);
		
		// Save straightened series
		saveAs("Tiff", resultsDir + StackName + "_Neurite_" + (n + 1) + "_series.tif");

	    // Make montage
	    count = nSlices();
	    run("Duplicate...", "title=montage_source duplicate");
	    selectWindow("montage_source");
	    run("Make Montage...",
	        "columns=1 rows=" + count +
	        " scale=1 first=1 last=" + count +
	        " increment=1 border=2 font=12 label");
	
	    rename(StackName + "_Neurite_" + (n + 1) + "_montage");
	    saveAs("Tiff", montageDir + StackName + "_Neurite_" + (n + 1) + "_montage.tif");
	
	    // Clean up only this neurite's temporary windows
	    close();
	
	    if (isOpen("montage_source")) {
	        selectWindow("montage_source");
	        close();
	    }
	
	    if (isOpen(outName)) {
	        selectWindow(outName);
	        close();
	    }
	
	    if (isOpen(dupName)) {
	        selectWindow(dupName);
	        close();
	    }
	
	    // Return to original image
	    selectWindow(StackName);
	    Stack.setFrame(1);
	    run("Select None");
	}
	close("ROI Manager");
	close("*");
}
exit("Done");