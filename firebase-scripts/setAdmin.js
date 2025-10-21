const admin = require("firebase-admin");
const serviceAccount = require("./serviceAccountKey.json");

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

const uid = "ySgnCRGO6fY84oK7olYul8WjoXn1"; // Remplace par l'UID réel

admin.auth().setCustomUserClaims(uid, { role: "admin" })
  .then(() => console.log("Rôle admin attribué avec succès !"))
  .catch((error) => console.error("Erreur :", error));
