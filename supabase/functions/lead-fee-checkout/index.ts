// =============================================================================
// lead-fee-checkout
//
// Creates a Paystack transaction for one unpaid completed-session lead fee.
// The provider is resolved from their access token; the browser never sends a
// provider id, amount or currency.
//
// Env:
//   PAYSTACK_SECRET_KEY  (required)
//   APP_URL              (optional, defaults to SUPABASE_URL)
// =============================================================================

import { serve } from "https://deno.land/std@0.208.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const token = (req.headers.get("Authorization") ?? "")
    .replace(/^Bearer\s+/i, "")
    .trim();
  if (!token) return json({ error: "Missing bearer token" }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const paystackKey = Deno.env.get("PAYSTACK_SECRET_KEY");
  if (!supabaseUrl || !serviceRoleKey || !paystackKey) {
    return json({ error: "Payment service is not configured" }, 500);
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: userData, error: userError } = await admin.auth.getUser(token);
  const user = userData?.user;
  if (userError || !user) return json({ error: "Not authenticated" }, 401);

  let body: { lead_fee_id?: string };
  try {
    body = await req.json();
  } catch {
    return json({ error: "Invalid JSON body" }, 400);
  }
  const leadFeeId = body.lead_fee_id;
  if (!leadFeeId) return json({ error: "lead_fee_id is required" }, 400);

  const { data: fee, error: feeError } = await admin
    .from("lead_fees")
    .select("id, provider_id, country_code, amount, currency, status")
    .eq("id", leadFeeId)
    .maybeSingle();

  if (feeError) return json({ error: feeError.message }, 500);
  if (!fee || fee.status !== "unpaid") {
    return json({ error: "Lead fee is not payable" }, 404);
  }

  const { data: provider, error: providerError } = await admin
    .from("providers")
    .select("id, user_id, business_name")
    .eq("id", fee.provider_id)
    .maybeSingle();

  if (providerError) return json({ error: providerError.message }, 500);
  if (!provider || provider.user_id !== user.id) {
    return json({ error: "You do not own this lead fee" }, 403);
  }

  // `FCFA` is the display symbol stored in the app; Paystack expects ISO
  // currency codes. Ghana already stores `GHS`.
  const paystackCurrency = fee.currency === "FCFA" ? "XOF" : fee.currency;
  const reference = `SL-LEAD-${fee.id}-${Date.now()}`;
  const callbackUrl = `${Deno.env.get("APP_URL") ?? supabaseUrl}/?lead_fee=${fee.id}`;

  const paystackResponse = await fetch(
    "https://api.paystack.co/transaction/initialize",
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${paystackKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        email: user.email,
        amount: Math.round(Number(fee.amount) * 100),
        currency: paystackCurrency,
        reference,
        callback_url: callbackUrl,
        metadata: {
          lead_fee_id: fee.id,
          provider_id: fee.provider_id,
          business_name: provider.business_name,
          type: "stylelink_lead_fee",
        },
      }),
    },
  );

  const paystackBody = await paystackResponse.json();
  if (!paystackResponse.ok || !paystackBody.status) {
    console.error("Paystack initialize failed:", paystackBody);
    return json(
      {
        error:
          paystackBody.message ??
          "Paystack could not initialize this transaction.",
      },
      502,
    );
  }

  await admin
    .from("lead_fees")
    .update({ paystack_reference: reference })
    .eq("id", fee.id)
    .eq("status", "unpaid");

  return json({
    authorization_url: paystackBody.data.authorization_url,
    reference,
  });
});
