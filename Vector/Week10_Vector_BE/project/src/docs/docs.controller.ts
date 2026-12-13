import {
  Controller,
  Get,
  Header,
  Param,
  Res,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import type { Response } from 'express';
import { join } from 'node:path';
import { openApiDocument } from './openapi';
@Controller('docs')
export class DocsController {
  @Get('openapi.json') json() {
    return openApiDocument;
  }
  @Get('assets/:file') asset(
    @Param('file') file: string,
    @Res() response: Response,
  ) {
    if (!['swagger-ui-bundle.js', 'swagger-ui.css'].includes(file))
      throw new NotFoundException();
    try {
      response.sendFile(
        require.resolve('swagger-ui-dist/' + file, {
          paths: [join(process.cwd(), 'tools/swagger')],
        }),
      );
    } catch {
      throw new ServiceUnavailableException(
        'Run npm run setup:swagger to install official Swagger UI assets.',
      );
    }
  }
  @Get() @Header('Content-Type', 'text/html; charset=utf-8') html() {
    return '<!doctype html><html lang="ko"><head><meta charset="UTF-8"><title>MovieLog Swagger</title><link rel="stylesheet" href="/docs/assets/swagger-ui.css"></head><body><div id="swagger-ui"></div><script src="/docs/assets/swagger-ui-bundle.js"></script><script>window.ui=SwaggerUIBundle({url:"/docs/openapi.json",dom_id:"#swagger-ui",persistAuthorization:false,docExpansion:"list",defaultModelsExpandDepth:0});</script></body></html>';
  }
}
