import { StockDraftService } from "../modules/catalog/stock-draft.service.js";
import { RecipeWorkflowService } from "../modules/catalog/recipe-workflow.service.js";
import { CatalogWorkflowService } from "../modules/catalog/catalog-workflow.service.js";
import { Router } from "express";
import type { Request,Response } from "express";
import type { Pool } from "pg";

import { CatalogService } from "../modules/catalog/catalog.service.js";

import {
  CatalogWriteService,
  CatalogWriteError
} from "../modules/catalog/catalog-write.service.js";

import {
  catalogQuerySchema,
  catalogResourceSchema
} from "../modules/catalog/catalog.schemas.js";

import {
  writeResourceSchema,
  resourceIdSchema
} from "../modules/catalog/catalog-write.schemas.js";

export function createCatalogRoutes(
  db: Pool,
  signingKey: ConstructorParameters<typeof CatalogService>[1],
  accessToken: (req: Request) => string
) {
  const router = Router();
  const service = new CatalogService(db,signingKey);
  const writer = new CatalogWriteService(db,signingKey);

  router.get("/:resource",async (req,res) => {
    const resource = catalogResourceSchema.parse(req.params.resource);
    const query = catalogQuerySchema.parse(req.query);

    const data = await service.list(
      accessToken(req),resource,query
    );

    return res.json({
      success: true,
      data,
      requestId: res.locals.requestId
    });
  });

  async function save(req: Request,res: Response) {
    try {
      const resource = writeResourceSchema.parse(req.params.resource);

      const id = req.method === "PATCH"
        ? resourceIdSchema.parse(req.params.id)
        : undefined;

      const data = await writer.save(
        accessToken(req),
        resource,
        req.body,
        res.locals.requestId,
        id
      );

      return res.status(id ? 200 : 201).json({
        success: true,
        data,
        requestId: res.locals.requestId
      });
    } catch (error) {
      if (error instanceof CatalogWriteError) {
        return res.status(error.status).json({
          success: false,
          error: {
            code: error.code,
            message: "Catalog operation could not be completed."
          },
          requestId: res.locals.requestId
        });
      }

      throw error;
    }
  }


  const workflow = new CatalogWorkflowService(db,signingKey);

  router.post("/workflows/execute",async (req,res) => {
    try {
      const data = await workflow.execute(
        accessToken(req),
        req.body,
        res.locals.requestId
      );

      return res.status(201).json({
        success: true,
        data,
        requestId: res.locals.requestId
      });

    } catch (error) {
      if (error instanceof CatalogWriteError) {
        return res.status(error.status).json({
          success: false,
          error: {
            code: error.code,
            message: "Catalog workflow could not be completed."
          },
          requestId: res.locals.requestId
        });
      }

      throw error;
    }
  });


  const recipeWorkflow = new RecipeWorkflowService(
    db,signingKey
  );

  router.post("/recipes/execute",async (req,res) => {
    try {
      const data = await recipeWorkflow.execute(
        accessToken(req),
        req.body,
        res.locals.requestId
      );

      return res.status(201).json({
        success: true,
        data,
        requestId: res.locals.requestId
      });
    } catch (error) {
      if (error instanceof CatalogWriteError) {
        return res.status(error.status).json({
          success: false,
          error: {
            code: error.code,
            message: "Recipe workflow could not be completed."
          },
          requestId: res.locals.requestId
        });
      }

      throw error;
    }
  });


  const stockDraft = new StockDraftService(
    db,signingKey
  );

  router.post("/stock-adjustments/draft",async (req,res) => {
    try {
      const data = await stockDraft.create(
        accessToken(req),
        req.body,
        res.locals.requestId
      );

      return res.status(201).json({
        success: true,
        data,
        requestId: res.locals.requestId
      });
    } catch (error) {
      if (error instanceof CatalogWriteError) {
        return res.status(error.status).json({
          success: false,
          error: {
            code: error.code,
            message: "Stock adjustment draft could not be saved."
          },
          requestId: res.locals.requestId
        });
      }

      throw error;
    }
  });

  router.post("/:resource",save);
  router.patch("/:resource/:id",save);

  return router;
}
