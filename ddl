
catch (error) {
  console.error("Report download error:", error);

  // Handle cancelled requests
  if (
    error?.name === "CanceledError" ||
    error?.code === "ERR_CANCELED"
  ) {
    console.log("Download cancelled by user.");
    return;
  }

  // Handle Blob responses (fallback)
  if (error instanceof Blob) {
    try {
      const errorText = await error.text();
      const errorJson = JSON.parse(errorText);

      showSnackBar(
        errorJson.message ||
          "Something went wrong, kindly try again.",
        "error",
      );
    } catch (parseError) {
      console.error("Error parsing Blob response:", parseError);

      showSnackBar(
        "Something went wrong, kindly try again.",
        "error",
      );
    }

    return;
  }

  // Handle parsed backend JSON responses
  if (error && typeof error === "object") {
    const errorMessage =
      error.message ||
      error.error ||
      error.data?.message;

    if (errorMessage) {
      showSnackBar(errorMessage, "error");
      return;
    }
  }

  // Handle actual network errors
  if (!error?.response && !error?.message) {
    showSnackBar(
      "Network Error: Could not connect to server",
      "error",
    );
    return;
  }

  showSnackBar(
    error?.message ||
      "Something went wrong, kindly try again.",
    "error",
  );
}
