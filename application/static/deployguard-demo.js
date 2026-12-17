(() => {
    const panel = document.getElementById("deployguard-demo");
    if (!panel) {
        return;
    }

    const status = document.getElementById("recovery-status");
    const details = document.getElementById("recovery-details");
    const button = document.getElementById("simulate-failure");
    const sessionKey = "deployguard-demo-failure-triggered";
    let failureTriggered = sessionStorage.getItem(sessionKey) === "true";

    if (failureTriggered) {
        button.disabled = true;
        button.textContent = "Demo Already Run";
    }

    async function checkHealth() {
        try {
            const response = await fetch("/health", { cache: "no-store" });
            const result = await response.json();

            if (response.ok && result.status === "healthy") {
                panel.dataset.state = "healthy";
                status.textContent = "CivicTrack is online.";
                details.textContent = failureTriggered
                    ? "Automatic recovery is complete. Open a new tab to run the demo again."
                    : "The application health check is passing.";
                button.disabled = failureTriggered;
                return;
            }
        } catch (error) {
            // A failed request also means the application is not currently reachable.
        }

        panel.dataset.state = "unavailable";
        status.textContent = "CivicTrack is unavailable.";
        details.textContent =
            "The health check is failing. Kubernetes should restart the application automatically.";
        button.disabled = true;
    }

    button.addEventListener("click", async () => {
        if (failureTriggered) {
            return;
        }

        button.disabled = true;
        details.textContent = "Triggering a real application failure...";

        try {
            const response = await fetch("/demo/failure", { method: "POST" });
            if (response.status !== 503) {
                throw new Error("The failure simulation could not be started.");
            }
            failureTriggered = true;
            sessionStorage.setItem(sessionKey, "true");
            button.textContent = "Demo Already Run";
            await checkHealth();
        } catch (error) {
            details.textContent = error.message;
            button.disabled = false;
        }
    });

    checkHealth();
    window.setInterval(checkHealth, 2000);
})();
