import { describe, expect, it } from "vitest";

const accounts = simnet.getAccounts();
const deployer = accounts.get("deployer")!;
const wallet1 = accounts.get("wallet_1")!;
const wallet2 = accounts.get("wallet_2")!;
const wallet3 = accounts.get("wallet_3")!;

describe("Revenue Splitting Contract", () => {
  
  it("should add beneficiaries successfully", () => {
    // Add beneficiary with 50% share
    const { result } = simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet1), Cl.uint(5000)],
      deployer
    );
    
    expect(result).toBeOk(Cl.bool(true));
  });

  it("should fail when non-owner tries to add beneficiary", () => {
    const { result } = simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet2), Cl.uint(3000)],
      wallet1
    );
    
    expect(result).toBeErr(Cl.uint(100)); // err-owner-only
  });

  it("should add multiple beneficiaries and verify percentages", () => {
    // Add three beneficiaries
    simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet1), Cl.uint(5000)], // 50%
      deployer
    );
    
    simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet2), Cl.uint(3000)], // 30%
      deployer
    );
    
    simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet3), Cl.uint(2000)], // 20%
      deployer
    );

    // Verify beneficiary count
    const { result: count } = simnet.callReadOnlyFn(
      "Auto-Revenue_splitting",
      "get-beneficiary-count",
      [],
      deployer
    );
    
    expect(count).toBeOk(Cl.uint(3));

    // Verify beneficiary info
    const { result: info } = simnet.callReadOnlyFn(
      "Auto-Revenue_splitting",
      "get-beneficiary-info",
      [Cl.principal(wallet1)],
      deployer
    );
    
    expect(info).toBeSome(
      Cl.tuple({
        percentage: Cl.uint(5000),
        "total-received": Cl.uint(0),
        active: Cl.bool(true)
      })
    );
  });

  it("should receive revenue and update total", () => {
    // Receive 1000 STX
    const { result } = simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "receive-revenue",
      [Cl.uint(1000)],
      wallet1
    );
    
    expect(result).toBeOk(Cl.uint(1000));

    // Check total revenue received
    const { result: total } = simnet.callReadOnlyFn(
      "Auto-Revenue_splitting",
      "get-total-revenue-received",
      [],
      deployer
    );
    
    expect(total).toBeOk(Cl.uint(1000));
  });

  it("should distribute revenue to beneficiaries", () => {
    // Setup: Add beneficiaries
    simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet1), Cl.uint(5000)], // 50%
      deployer
    );
    
    simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet2), Cl.uint(5000)], // 50%
      deployer
    );

    // Receive revenue
    simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "receive-revenue",
      [Cl.uint(10000)],
      wallet3
    );

    // Get initial balances
    const wallet1Before = simnet.getAssetsMap().get("STX")?.get(wallet1) || 0;
    const wallet2Before = simnet.getAssetsMap().get("STX")?.get(wallet2) || 0;

    // Distribute to all beneficiaries
    const { result } = simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "distribute-all-5",
      [],
      deployer
    );
    
    expect(result).toBeOk(Cl.bool(true));

    // Verify balances increased
    const wallet1After = simnet.getAssetsMap().get("STX")?.get(wallet1) || 0;
    const wallet2After = simnet.getAssetsMap().get("STX")?.get(wallet2) || 0;

    expect(wallet1After).toBeGreaterThan(wallet1Before);
    expect(wallet2After).toBeGreaterThan(wallet2Before);
  });

  it("should update beneficiary percentage", () => {
    // Add beneficiary
    simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet1), Cl.uint(5000)],
      deployer
    );

    // Update percentage
    const { result } = simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "update-beneficiary-percentage",
      [Cl.principal(wallet1), Cl.uint(7500)],
      deployer
    );
    
    expect(result).toBeOk(Cl.bool(true));

    // Verify updated percentage
    const { result: info } = simnet.callReadOnlyFn(
      "Auto-Revenue_splitting",
      "get-beneficiary-info",
      [Cl.principal(wallet1)],
      deployer
    );
    
    expect(info).toBeSome(
      Cl.tuple({
        percentage: Cl.uint(7500),
        "total-received": Cl.uint(0),
        active: Cl.bool(true)
      })
    );
  });

  it("should deactivate and reactivate beneficiary", () => {
    // Add beneficiary
    simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet1), Cl.uint(5000)],
      deployer
    );

    // Deactivate
    const { result: deactivate } = simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "deactivate-beneficiary",
      [Cl.principal(wallet1)],
      deployer
    );
    
    expect(deactivate).toBeOk(Cl.bool(true));

    // Verify deactivated
    const { result: info1 } = simnet.callReadOnlyFn(
      "Auto-Revenue_splitting",
      "get-beneficiary-info",
      [Cl.principal(wallet1)],
      deployer
    );
    
    expect(info1).toBeSome(
      Cl.tuple({
        percentage: Cl.uint(5000),
        "total-received": Cl.uint(0),
        active: Cl.bool(false)
      })
    );

    // Reactivate
    const { result: reactivate } = simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "reactivate-beneficiary",
      [Cl.principal(wallet1)],
      deployer
    );
    
    expect(reactivate).toBeOk(Cl.bool(true));

    // Verify reactivated
    const { result: info2 } = simnet.callReadOnlyFn(
      "Auto-Revenue_splitting",
      "get-beneficiary-info",
      [Cl.principal(wallet1)],
      deployer
    );
    
    expect(info2).toBeSome(
      Cl.tuple({
        percentage: Cl.uint(5000),
        "total-received": Cl.uint(0),
        active: Cl.bool(true)
      })
    );
  });

  it("should reject invalid percentage", () => {
    // Try to add beneficiary with 0%
    const { result: zero } = simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet1), Cl.uint(0)],
      deployer
    );
    
    expect(zero).toBeErr(Cl.uint(101)); // err-invalid-percentage

    // Try to add beneficiary with > 100%
    const { result: over } = simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet2), Cl.uint(10001)],
      deployer
    );
    
    expect(over).toBeErr(Cl.uint(101)); // err-invalid-percentage
  });

  it("should distribute to individual beneficiary", () => {
    // Add beneficiary
    simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "add-beneficiary",
      [Cl.principal(wallet1), Cl.uint(5000)],
      deployer
    );

    // Receive revenue
    simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "receive-revenue",
      [Cl.uint(10000)],
      wallet2
    );

    // Distribute to beneficiary at index 0
    const { result } = simnet.callPublicFn(
      "Auto-Revenue_splitting",
      "distribute-to-beneficiary",
      [Cl.uint(0)],
      deployer
    );
    
    expect(result).toBeOk(Cl.uint(5000)); // 50% of 10000
  });
});