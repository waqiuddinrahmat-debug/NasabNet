const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();

/**
 * Allows a user to join an editor's tree.
 * 1. Validates that the current user and the editor exist.
 * 2. Changes the current user's role to 'user'.
 * 3. Copies the editor's 'owner_uid' to the current user's document.
 * 4. Copies tree-related metadata (`hasFamilyTree`, `self_node_id`) to the user.
 */
exports.joinTree = functions.region("asia-southeast1") // <-- IMPORTANT: Keep your region!
    .https.onCall(async (data, context) => {
    
    // Check for authentication
    if (!context.auth) {
        throw new functions.https.HttpsError(
            "unauthenticated",
            "You must be logged in to join a tree."
        );
    }

    const currentUserUid = context.auth.uid;
    const editorUid = data.editorUid; // This is the "share code"

    if (!editorUid || typeof editorUid !== "string") {
        throw new functions.https.HttpsError(
            "invalid-argument",
            "A valid editor code must be provided."
        );
    }

    const db = admin.firestore();

    try {
        const editorUserDoc = await db.collection("users").doc(editorUid).get();

        // 1. Validate the editor's code
        if (!editorUserDoc.exists) {
            throw new functions.https.HttpsError(
                "not-found",
                "The provided share code is not valid."
            );
        }

        const editorData = editorUserDoc.data();
        if (editorData.role !== "editor") {
            throw new functions.https.HttpsError(
                "permission-denied",
                "The provided code does not belong to an editor."
            );
        }

        // --- THIS IS THE CRITICAL NEW LOGIC ---
        // 2. Update the current user's document
        const currentUserRef = db.collection("users").doc(currentUserUid);
        await currentUserRef.update({
            role: "user", // Change role to 'user'
            owner_uid: editorUid, // Link them to the editor's data
            hasFamilyTree: editorData.hasFamilyTree, // Sync the tree status
            self_node_id: editorData.self_node_id,   // Sync the root node
        });
        // --- END OF NEW LOGIC ---

        return {
            success: true,
            message: "Successfully joined the family tree!",
        };

    } catch (error) {
        console.error("Error in joinTree function:", error);
        // Re-throw specific errors or a generic one for security
        if (error instanceof functions.https.HttpsError) {
            throw error;
        }
        throw new functions.https.HttpsError(
            "internal",
            "An internal error occurred while trying to join the tree."
        );
    }
});
