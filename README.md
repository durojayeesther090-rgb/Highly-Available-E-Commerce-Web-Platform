# Highly Available E-Commerce Web Platform

## Business Scenario

An e-commerce company runs steady traffic on a normal day — but during promotions and flash sales, demand spikes sharply and unpredictably. A single web server can't absorb that swing: it either sits over-provisioned and wastes cost on quiet days, or it falls over under load during the exact moments that matter most for revenue.

**The requirement:** a platform that distributes incoming traffic across multiple web servers and can scale compute resources horizontally — adding capacity automatically when demand rises, and scaling back down when it settles — without downtime or a single point of failure.

## Solution

A load-balanced, horizontally-scalable web tier built on Azure Virtual Machine Scale Sets (VMSS), fronted by a Load Balancer, with product/static data served from Blob Storage.

```
                    Internet
                       |
                 Load Balancer
                       |
          +------------+------------+
          |                         |
      VMSS VM 1                 VMSS VM 2
          |                         |
          +------------+------------+
                       |
                    Storage
                       |
             Product / Static Data
```

- **Load Balancer** — single entry point, distributes incoming requests evenly across all healthy web instances.
- **VM Scale Set (2+ instances)** — the web tier itself; identical VM instances run the storefront and can grow or shrink based on demand.
- **Blob Storage** — decoupled from compute, holding product images and static assets so the web tier stays stateless and any instance can serve any request.

## Why This Architecture

Vertical scaling (making one VM bigger) has a hard ceiling and requires downtime to resize. It also leaves the business exposed to a single point of failure — if that one VM goes down, the storefront goes down with it.

Horizontal scaling avoids both problems:

- **No downtime to scale** — new instances join the Load Balancer's pool live, with zero interruption to shoppers already on the site.
- **No single point of failure** — if one instance fails, the Load Balancer routes traffic to the healthy ones; the storefront stays up.
- **Cost tracks demand** — capacity expands for a promotion and contracts afterward, instead of paying for peak-day capacity year-round.
- **Effectively no ceiling** — additional instances can be added well beyond what any single VM could handle.

This is the same pattern used by real-world e-commerce platforms to survive high-traffic events like Black Friday sales.

## Implementation

Built on Azure using the CLI, inside a policy-restricted lab sandbox (KodeKloud) — which meant working within real subscription-level guardrails rather than a fully open environment. That constraint is treated as part of the deliverable: every restriction hit is documented below alongside how it was diagnosed and resolved or worked around.

**Deployed:**
- Virtual network and subnet for the web tier
- VM Scale Set (2 instances) with an integrated Load Balancer
- nginx web response running on both instances, confirming the tier serves live traffic
- Blob Storage account and container for product/static data

**Attempted, blocked by subscription policy:**
- CPU-based autoscale rules (scale-out above 70% CPU, scale-in below a lower threshold) — rejected outright by the sandbox's policy engine. This is documented as a platform-level constraint, not a design gap: the autoscale rule definitions were correct and would take effect immediately on a subscription without that restriction.

## Findings

| Component | Result |
|---|---|
| Network (VNet/subnet) | ✅ Deployed |
| Web tier (VMSS + Load Balancer) | ✅ Deployed — required forcing a standard-tier disk configuration after the sandbox rejected a premium-disk default |
| Web response verification | ✅ Confirmed live on both instances |
| Storage (product/static data) | ✅ Deployed |
| Autoscale rules | ❌ Blocked by sandbox policy (`RequestDisallowedByPolicy`, confirmed on repeat attempts) — architecture and rule logic documented as designed, pending an unrestricted subscription |

## Screenshots

See [`/screenshots`](./screenshots) for the deployed Load Balancer, VMSS instance health, the policy-block evidence for autoscale, and web-tier response verification.

## Tools

Azure CLI, Azure Virtual Machine Scale Sets, Azure Load Balancer, Azure Blob Storage.
