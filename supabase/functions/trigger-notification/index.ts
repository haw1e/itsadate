// En: supabase/functions/trigger-notification/index.ts

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { JWT } from "npm:google-auth-library@9";

// --- INICIO: Lógica para autenticación con API V1 ---
// Esta función genera un token de acceso temporal para autorizar nuestras peticiones a Firebase.
async function getAccessToken(serviceAccount: any) {
  const jwtClient = new JWT({
    email: serviceAccount.client_email,
    key: serviceAccount.private_key,
    scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
  });
  const tokens = await jwtClient.authorize();
  return tokens.access_token;
}
// --- FIN: Lógica para autenticación con API V1 ---

// Esta función envía la notificación usando la API V1 de Firebase.
async function sendFcmV1Notification(accessToken: string, projectId: string, fcmToken: string, title: string, body: string, data: object = {}) {
  const fcmEndpoint = `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`;

  const message = {
    message: {
      token: fcmToken,
      notification: { title, body },
      data: data, // Aquí podríamos enviar datos extra para que la app reaccione.
    },
  };

  const response = await fetch(fcmEndpoint, {
    method: "POST",
    headers: {
      "Authorization": `Bearer ${accessToken}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(message),
  });

  if (!response.ok) {
    const errorBody = await response.text();
    console.error("FCM v1 send error:", errorBody);
  } else {
    console.log("✅ Notificación (V1) enviada a:", fcmToken.substring(0, 15) + "...");
  }
}

// El servidor principal que escucha los webhooks de Supabase.
serve(async (req: Request) => {
  console.log("🚀 Edge Function iniciada. Procesando nueva petición...");
  try {
    // 1. Obtener las credenciales seguras que guardamos en Supabase.
    const serviceAccountJson = Deno.env.get("FCM_SERVICE_ACCOUNT_JSON");
    if (!serviceAccountJson) {
      console.error("Error: El secreto FCM_SERVICE_ACCOUNT_JSON no está configurado.");
      return new Response("Error: El secreto FCM_SERVICE_ACCOUNT_JSON no está configurado.", { status: 500 });
    }
    const serviceAccount = JSON.parse(serviceAccountJson);
    const accessToken = await getAccessToken(serviceAccount);
    const projectId = serviceAccount.project_id;

    // 2. Crear un cliente de Supabase para consultar la base de datos.
    const supabaseClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")! // Usamos la clave de servicio para saltar el RLS
    );

    // 3. Leer los datos que nos envía el webhook.
    const payload = await req.json();
    console.log("📦 Payload recibido del webhook:", JSON.stringify(payload, null, 2));
    const { table, record, old_record, type } = payload;

    let recipientId: number | null = null;
    let title = "";
    let body = "";
    let data: { [key: string]: string } = {};

    // 4. Lógica para decidir qué notificación enviar según la tabla y el evento.
    switch (table) {
      case "daily_messages":
        if (type === "INSERT") {
          const { relationship_id, user_id: senderId } = record;
          const { data: rel } = await supabaseClient.from("relationships").select("user1_id, user2_id").eq("id", relationship_id).single();
          if (rel) {
            recipientId = rel.user1_id === senderId ? rel.user2_id : rel.user1_id;
            title = "¡Te ha llegado un mensaje! ❤️";
            body = `Tu pareja te ha dejado un mensajito.`;
            data = { 'screen': '/relationship' };
            console.log(`Preparando notificación para el mensaje. Destinatario: ${recipientId}`);
          } else {
            console.log("No se encontró la relación para el mensaje.");
          }
        }
        break;

      case "dates":
        if (type === "INSERT") {
          console.log("Procesando nueva cita...");
          const { relationship_id, created_by: creatorId } = record;
          const { data: rel } = await supabaseClient.from("relationships").select("user1_id, user2_id").eq("id", relationship_id).single();
          const { data: creator } = await supabaseClient.from("users").select("name").eq("id", creatorId).single();
          
          if (rel && creator) {
            recipientId = rel.user1_id === creatorId ? rel.user2_id : rel.user1_id;
            title = "¡Es una cita!";
            body = `¡${creator.name} ha agregado una nueva cita!`;
            data = { 'screen': '/' };
            console.log(`Preparando notificación de cita. Destinatario: ${recipientId}`);
          } else {
             console.log("Error: No se encontró la relación o el creador de la cita.", { rel, creator });
          }
        }
        break;

      case "relationships":
        if (type === "INSERT" && record.status === "pending") {
          recipientId = record.user2_id;
          const { data: sender } = await supabaseClient.from("users").select("name").eq("id", record.user1_id).single();
          title = "¡Te han invitado a formar una relación!";
          body = `${sender?.name || 'Alguien'} quiere conectar contigo. ¡Abre la app para aceptar!`;
          data = { 'screen': '/relationship' };
          console.log(`Preparando invitación. Destinatario: ${recipientId}`);
        } else if (type === "UPDATE" && record.status === "accepted" && old_record.status === "pending") {
          recipientId = record.user1_id; // Notificar al que envió la invitación
          const { data: acceptor } = await supabaseClient.from("users").select("name").eq("id", record.user2_id).single();
          if (acceptor) {
            title = `¡${acceptor.name} ha aceptado tu invitación!`;
            body = "¡Ya están conectados! Ahora pueden crear citas y dejarse mensajes.";
            data = { 'screen': '/relationship' };
            console.log(`Preparando aceptación de relación. Destinatario: ${recipientId}`);
          }
        }
        break;
      default:
        console.log(`Tabla no manejada en el switch: ${table}`);
    }

    // 5. Si encontramos un destinatario, buscamos su token y enviamos la notificación.
    if (recipientId && title && body) {
      console.log(`🔍 Buscando fcm_token para el usuario ID: ${recipientId}`);
      const { data: recipientUser } = await supabaseClient.from("users").select("fcm_token").eq("id", recipientId).single();
      if (recipientUser?.fcm_token) {
        console.log(`🚀 Token encontrado, intentando enviar Firebase V1 a: ${recipientUser.fcm_token.substring(0, 10)}...`);
        await sendFcmV1Notification(accessToken, projectId, recipientUser.fcm_token, title, body, data);
      } else {
        console.log(`El usuario ${recipientId} no tiene un fcm_token registrado.`);
      }
    } else {
      console.log("No se cumplen las condiciones para enviar una notificación.");
    }

    return new Response(JSON.stringify({ message: "Procesado con API V1" }), {
      headers: { "Content-Type": "application/json" },
      status: 200,
    });
  } catch (error) {
    console.error("❌ Error no capturado en la función:", error);
    const errorMessage = error instanceof Error ? error.message : "Error desconocido en la Edge Function";
    return new Response(JSON.stringify({ error: errorMessage }), { status: 500, headers: { "Content-Type": "application/json" } });
  }
});
