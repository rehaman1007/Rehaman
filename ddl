import { useState } from "react";
import {
  Drawer,
  Button,
  MenuItem,
  Stack,
  TextField,
  Typography,
  IconButton,
  CircularProgress,
  Box,
} from "@mui/material";
import CloseIcon from "@mui/icons-material/Close";
import ContentCopyIcon from "@mui/icons-material/ContentCopy";
import DeleteOutlineIcon from "@mui/icons-material/DeleteOutline";
import useCustomSnackbar from "../../../utils/useCustomSnackbar";
import { encryptPayload, decryptPayload } from "../../../utils/cryptoUtil";
import { useSelector } from "react-redux";

export default function CryptoDrawer({ isOpen, setIsOpen }) {
  const showSnackbar = useCustomSnackbar();
  const [mode, setMode] = useState("encrypt");
  const [input, setInput] = useState("");
  const [output, setOutput] = useState("");
  const [loading, setLoading] = useState(false);
  const sessionKey = useSelector(
    (state) => state?.auth?.payloadEncryptionKey || null,
  );

  const handleClose = () => setIsOpen(false);

  const reset = () => {
    setInput("");
    setOutput("");
  };

  const handleProcess = async () => {
    if (!sessionKey) {
      showSnackbar(
        "Unable to fetch session key. Please log in again.",
        "warning",
      );
      return;
    }
    if (!input.trim()) {
      showSnackbar("Please enter text to process.", "warning");
      return;
    }

    setLoading(true);
    try {
      if (mode === "encrypt") {
        // encryptPayload expects an object; pass a wrapper so decrypt can recover the string
        const result = await encryptPayload({ text: input }, sessionKey);
        setOutput(result);
      } else {
        const result = await decryptPayload(input, sessionKey);
        // The utility returns the decoded JSON string — extract the text field
        try {
          const parsed = JSON.parse(result);
          setOutput(
            typeof parsed === "object" && parsed !== null
              ? (parsed.text ?? result)
              : result,
          );
        } catch {
          setOutput(result);
        }
      }
      showSnackbar(
        mode === "encrypt"
          ? "Encryption successful."
          : "Decryption successful.",
        "success",
      );
    } catch (error) {
      setOutput("");
      showSnackbar(error.message || "Unable to process the input.", "error");
    } finally {
      setLoading(false);
    }
  };

  const handleCopy = async () => {
    try {
      await navigator.clipboard.writeText(output);
      showSnackbar("Copied to clipboard.", "success");
    } catch {
      showSnackbar("Failed to copy.", "error");
    }
  };

  return (
    <Drawer
      anchor="right"
      open={isOpen}
      onClose={handleClose}
      PaperProps={{
        sx: {
          width: { xs: "100%", sm: 440 },
          border: "none",
          display: "flex",
          flexDirection: "column",
        },
      }}
    >
      {/* Header */}
      <Box
        sx={{
          p: 2,
          pb: 0,
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          flexShrink: 0,
        }}
      >
        <Typography variant="h6" fontWeight={600}>
          Payload Crypto
        </Typography>
        <IconButton onClick={handleClose} size="small" aria-label="Close">
          <CloseIcon />
        </IconButton>
      </Box>

      {/* Scrollable content */}
      <Box sx={{ p: 2, overflowY: "auto", flex: 1 }}>
        <Stack spacing={2.5}>
          <TextField
            select
            label="Operation"
            value={mode}
            onChange={(e) => {
              setMode(e.target.value);
              setOutput("");
            }}
            size="small"
          >
            <MenuItem value="encrypt">Encrypt</MenuItem>
            <MenuItem value="decrypt">Decrypt</MenuItem>
          </TextField>

          <TextField
            label={mode === "encrypt" ? "Plain text" : "Encrypted payload"}
            placeholder={
              mode === "encrypt"
                ? "Enter text to encrypt…"
                : "Paste the IV:Ciphertext string…"
            }
            multiline
            minRows={3}
            maxRows={8}
            value={input}
            onChange={(e) => setInput(e.target.value)}
            fullWidth
            size="small"
          />

          <Button
            variant="contained"
            onClick={handleProcess}
            disabled={loading}
            startIcon={
              loading ? <CircularProgress size={18} color="inherit" /> : null
            }
            fullWidth
            sx={{ py: 1.2 }}
          >
            {loading
              ? "Processing…"
              : mode === "encrypt"
                ? "Encrypt"
                : "Decrypt"}
          </Button>

          {output && (
            <>
              <TextField
                label="Output"
                multiline
                minRows={3}
                maxRows={8}
                value={output}
                InputProps={{ readOnly: true }}
                fullWidth
                size="small"
                sx={{
                  "& .MuiOutlinedInput-root": {
                    bgcolor: "action.hover",
                    borderRadius: 1,
                  },
                }}
              />
              <Stack direction="row" spacing={1}>
                <Button
                  variant="outlined"
                  startIcon={<ContentCopyIcon />}
                  onClick={handleCopy}
                  sx={{ flex: 1 }}
                >
                  Copy
                </Button>
                <Button
                  variant="outlined"
                  color="inherit"
                  startIcon={<DeleteOutlineIcon />}
                  onClick={reset}
                  sx={{ flex: 1 }}
                >
                  Clear
                </Button>
              </Stack>
            </>
          )}
        </Stack>
      </Box>
    </Drawer>
  );
}
