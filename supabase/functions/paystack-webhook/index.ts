// =============================================================================
// paystack-webhook
//
// Verifies the x-paystack-signature HMAC and settles the matching lead fee.
// Configure this URL in the Paystack dashboard:
//   https://<project-ref>.supabase.co/functions/v1/paystack-webhook
//
// Env:
//   PAYSTACK_SECRET_KEY  (required)
// =============================================================================

import { serve } from "https://deno.land/std@0.208.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

async function hmacSha512(secret: string, body: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-512" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "HMAC",
    key,
    new TextEncoder().encode(body),
  );
  return Array.from(new Uint8Array(signature))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

serve(async (req: Request) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  const secret = Deno.env.get("PAYSTACK_SECRET_KEY");
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!secret || !supabaseUrl || !serviceRoleKey) {
    return new Response("Not configured", { status: 500 });
  }

  const rawBody = await req.text();
  const expected = await hmacSha512(secret, rawBody);
  const supplied = req.headers.get("x-paystack-signature") ?? "";
  if (expected !== supplied) {
    return new Response("Invalid signature", { status: 401 });
  }

  let event: {
    event?: string;
    data?: {
      reference?: string;
      status?: string;
      amount?: number;
      currency?: string;
      metadata?: { lead_fee_id?: string };
    };
  };
  try {
    event = JSON.parse(rawBody);
  } catch {
    return new Response("Invalid JSON", { status: 400 });
  }

  if (
    event.event !== "charge.success" ||
    event.data?.status !== "success" ||
    !event.data.metadata?.lead_fee_id
  ) {
    return new Response("Ignored", { status: 200 });
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const leadFeeId = event.data.metadata.lead_fee_id;
  const { data: fee, error: feeError } = await admin
    .from("lead_fees")
    .select("amount, currency, status")
    .eq("id", leadFeeId)
    .maybeSingle();

  if (feeError) {
    console.error("Could not read lead fee:", feeError.message);
    return new Response("Settlement failed", { status: 500 });
  }
  if (!fee) return new Response("Unknown lead fee", { status: 404 });
  if (fee.status === "paid") return new Response("OK", { status: 200 });

  const expectedCurrency = fee.currency === "FCFA" ? "XOF" : fee.currency;
  const expectedAmount = Math.round(Number(fee.amount) * 100);
  if (
    Number(event.data.amount) !== expectedAmount ||
    (event.data.currency ?? "").toUpperCase() !==
      expectedCurrency.toUpperCase()
  ) {
    console.error("Lead fee amount/currency mismatch", {
      leadFeeId,
      expectedAmount,
      expectedCurrency,
      paidAmount: event.data.amount,
      paidCurrency: event.data.currency,
    });
    return new Response("Amount mismatch", { status: 400 });
  }

  const { error } = await admin
    .from("lead_fees")
    .update({
      status: "paid",
      paid_at: new Date().toISOString(),
      paystack_reference: event.data.reference ?? null,
    })
    .eq("id", leadFeeId)
    .eq("status", "unpaid");

  if (error) {
    console.error("Could not settle lead fee:", error.message);
    return new Response("Settlement failed", { status: 500 });
  }

  return new Response("OK", { status: 200 });
});
