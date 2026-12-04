export const modules=[
{key:'overview',label:'Command Center',group:'Workspace',href:'/command-center',status:'Archived',description:'Matched experiment overview and release navigation.'},
{key:'operations',label:'Operations Intelligence',group:'Operations',href:'/archived-operations',status:'Archived',description:'Date filters, daily trends, comparisons and CSV exports.'},
{key:'receiving',label:'Receiving & storage',group:'Operations',href:'/receiving-intelligence',status:'Archived',description:'Inbound flows, storage constraints, matched policy comparison and daily drill-down.'},
{key:'inventory',label:'Inventory & ICQA',group:'Operations',href:'/inventory-intelligence',status:'Archived',description:'Cycle count work queue, variance lab, ledger integrity and inventory history.'},
{key:'finance',label:'Financial intelligence',group:'Operations',href:'/financial-intelligence',status:'Archived',description:'Modeled income, financial comparisons, inventory exposure and cost sensitivity.'},
{key:'predictive',label:'Predictive research',group:'Engineering & research',href:'https://github.com/vmtl/ghost-warehouse/blob/main/docs/evidence/predictive-replenishment-2026-01-30.json',status:'Evidence only',description:'Matched replenishment experiment and negative findings.'},
{key:'engineering',label:'Data Engineering Explorer',group:'Engineering & research',href:'/data-engineering',status:'Archived',description:'Schema, SQL, Python, ETL, lineage and quality registry.'},
{key:'pipelines',label:'Pipeline Control Center',group:'Engineering & research',href:'/pipeline-control',status:'Archived',description:'Reconciliation, replay validation and performance measurements.'},
{key:'research',label:'Research case studies',group:'Engineering & research',href:'/portfolio#case-studies',status:'Archived',description:'Controlled experiments, business outcomes and limitations.'},
] as const;
