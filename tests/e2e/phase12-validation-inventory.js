(async () => {
    const api = "http://localhost:4400/api/v1";
    const branchId = "dba5e709-3d23-43dd-bcf8-2096a93321e0";
    const shiftId = "35b27e05-baef-4bbc-822f-3ad949f12284";
    const methodId = "a1200000-0000-4000-8000-000000000006";
    const variantId = "a1300000-0000-4000-8000-000000000007";
    const paymentPath = "/staff/finance/cash-settlement";
    const results = [];

    if (location.origin !== "http://localhost:5184") {
        throw new Error("Use validation frontend 5184");
    }

    async function check(name,path,status,body) {
        const response = await fetch(api+path,{
            credentials:"include",
            method:body ? "POST":"GET",
            ...(body ? {
                headers:{"Content-Type":"application/json"},
                body:JSON.stringify(body)
            }:{})
        });

        const data = await response.json();

        results.push({
            name,
            expected:status,
            actual:response.status,
            result:response.status===status?"PASS":"FAIL"
        });

        if(response.status!==status) {
            console.table(results);
            console.error(data);
            throw new Error(name+" failed");
        }

        console.log(name+": PASS");
        return data;
    }

    await check("Readiness","/ready",200);
    await check("Authentication","/staff/auth/me",200);

    const m = "/staff/selling/mutations";
    const w = "/staff/selling/workflow";

    async function detail(orderId) {
        return (await check(
            "Order retrieval",
            w+"/detail?resource=orders&branchId="+branchId+"&id="+orderId,
            200
        )).data;
    }

    async function prepare(orderId,quantity) {
        const order = await check("Create order",m+"/orders/create",201,{
            branchId,orderId,shiftId,
            channel:"POS",orderType:"TAKEAWAY",
            items:[{itemId:crypto.randomUUID(),variantId,quantity}]
        });

        const dispatchId = crypto.randomUUID();

        await check("Dispatch",m+"/orders/dispatch",200,{
            branchId,orderId,dispatchId,
            version:Number(order.data.version)
        });

        const list = await check(
            "Ticket discovery",
            w+"/list?resource=tickets&limit=100&branchId="+branchId,
            200
        );

        let ticket=list.data.items.find(
            x=>x.order_id===orderId && x.dispatch_id===dispatchId
        );

        if(!ticket) throw new Error("Ticket missing");

        for(const status of ["PREPARING","READY","SERVED"]) {
            const next=await check(status,m+"/kitchen/progress",200,{
                branchId,ticketId:ticket.id,
                version:Number(ticket.version),status
            });

            ticket=next.data.ticket;
        }

        return await detail(orderId);
    }

    const failedId="a1600000-0000-4000-8000-000000000001";
    const successId="a1600000-0000-4000-8000-000000000002";

    const failed=await prepare(failedId,6);

    const rejection=await check(
        "Insufficient stock protection",paymentPath,409,{
            branchId,orderId:failedId,methodId,
            version:Number(failed.version),
            idempotencyKey:"a1600000-0000-4000-8000-000000000003",
            tenderedMinor:"600000"
        }
    );

    if(rejection.error?.code!=="INSUFFICIENT_STOCK") {
        throw new Error("Unexpected rejection reason");
    }

    const unchanged=await detail(failedId);

    if(unchanged.status!=="SERVED" || unchanged.payment_status!=="UNPAID") {
        throw new Error("Rollback failed");
    }

    const good=await prepare(successId,2);

    const payment={
        branchId,orderId:successId,methodId,
        version:Number(good.version),
        idempotencyKey:"a1600000-0000-4000-8000-000000000004",
        tenderedMinor:"200000"
    };

    const paid=await check(
        "Cash and inventory settlement",paymentPath,201,payment
    );

    if(paid.data.stockMovementCount!==2) {
        throw new Error("Stock movement count incorrect");
    }

    await check("Duplicate payment blocked",paymentPath,409,payment);

    const final=await detail(successId);

    if(final.status!=="COMPLETED" || final.payment_status!=="PAID") {
        throw new Error("Final financial state incorrect");
    }

    console.table(results);
    console.log("TOTAL:",results.length+"/"+results.length);
    console.log("STOCK MOVEMENTS:",paid.data.stockMovementCount);
    console.log("FINAL RESULT: PASS");
})();